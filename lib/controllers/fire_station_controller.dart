import 'dart:async';
import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:playbox/controllers/fire_station_town.dart';
import 'package:playbox/controllers/hotspot.dart';
import 'package:playbox/controllers/parent_settings_controller.dart';
import 'package:playbox/ports/audio_port.dart';
import 'package:playbox/ports/clock.dart';

/// Visual effect types emitted by [FireStationController] for the Flame canvas.
enum FireStationEffectType {
  /// Fires once when a touch starts spraying, so even a tap that lifts before
  /// the next frame shows its stream.
  waterStream,
  waterSplash,
  fireExtinguished,
  fireTruckBounce,
  waveCelebration,
  sleepyZzz,

  /// A tapped cloud puffs.
  cloudPuff,
}

/// Transient visual effect event emitted by [FireStationController].
class FireStationEffectEvent {
  /// Creates a Fire Station visual effect event at [position].
  const FireStationEffectEvent({
    required this.type,
    required this.position,
    this.targetPosition,
    this.subdued = false,
  });

  /// Kind of visual effect to spawn.
  final FireStationEffectType type;

  /// Origin coordinate in virtual World space.
  final Offset position;

  /// Optional destination coordinate for directional water streams.
  final Offset? targetPosition;

  /// Whether Quiet Mode asks the canvas to soften celebratory sparkles.
  final bool subdued;
}

/// Active pop-up fire Hotspot on one of the Fire Station's scenic slots.
class PopUpFire {
  /// Creates an active fire at [slotIndex] and [position].
  const PopUpFire({
    required this.slotIndex,
    required this.position,
    required this.spawnedAt,
  });

  /// Index into [FireStationController.fireSlots].
  final int slotIndex;

  /// Center coordinate in virtual World space.
  final Offset position;

  /// Timestamp when this fire popped up.
  final DateTime spawnedAt;
}

/// Pure-Dart controller for the simplified Fire Station World.
class FireStationController extends ChangeNotifier {
  /// Creates a Fire Station controller backed by [audio], [clock], and [parentSettings].
  FireStationController({
    required this._audio,
    required this._clock,
    required ParentSettingsController parentSettings,
    math.Random? random,
  }) : _parentSettings = parentSettings,
       _random = random ?? math.Random(),
       _wasSleeping = parentSettings.windDownActive {
    _townHotspots = buildTownHotspots(
      onReact: _reactToTownHotspot,
      truckRect: () => truckHitRect,
    );
    _parentSettings.addListener(_handleParentSettingsChanged);
    if (!isSleeping) {
      _spawnInitialWave(_clock.now());
    }
  }

  /// Fixed virtual landscape viewport size for the Fire Station canvas.
  static const Size defaultViewportSize = Size(1366, 1024);

  /// Center of the Fire Truck Toy, parked beside the station's bay door on
  /// the upper half of the street.
  static const Offset defaultTruckPosition = Offset(720, 734);

  /// Display dimensions for the Fire Truck Toy, about 1.6 times its first
  /// size with the same proportions.
  static const Size defaultTruckSize = Size(416, 246);

  /// The street across the bottom of the scene; traffic keeps to its lower
  /// half.
  static const Rect streetBand = fireStationStreetBand;

  /// Display and target size of one pop-up fire.
  static const Size fireSlotSize = Size(136, 146);

  /// Six scenic fire slots clear of Home, Parent Gate, the Fire Truck and
  /// every town Hotspot.
  static const List<Offset> scenicFireSlots = [
    Offset(150, 500),
    Offset(380, 530),
    Offset(410, 330),
    Offset(745, 435),
    Offset(1080, 390),
    Offset(1060, 580),
  ];

  /// Generous radial hit distance around active fire centers in virtual units.
  static const double fireHitRadius = 130.0;

  /// Number of extinguished fires required to trigger a wave celebration.
  static const int waveTarget = 5;

  /// Delay before a replacement pop-up fire appears after an extinguish.
  static const Duration replacementSpawnDelay = Duration(milliseconds: 1000);

  /// Duration of the end-of-wave celebratory water fountain and sparkle burst.
  static const Duration waveCelebrationDuration = Duration(milliseconds: 1200);

  /// Minimum interval between continuous water-spray audio cues while dragging.
  static const Duration dragSprayAudioInterval = Duration(milliseconds: 250);

  /// Duration the Fire Truck flashes lights and bounces after a tap.
  static const Duration truckReactionDuration = Duration(milliseconds: 1600);

  /// Distance a touch must travel from where it landed before a Hotspot
  /// touch becomes a water stream.
  static const double dragThreshold = 12.0;

  /// Most ground fires that may burn at once.
  static const int maxConcurrentFires = 2;

  /// Longest step the town's traffic and walkers take in one tick, so a
  /// stalled frame or a resumed app does not teleport them.
  static const Duration maxTownStep = Duration(milliseconds: 100);

  static const double _truckHitPadding = 20.0;

  static const double _truckArtAspect = 640 / 450;

  static const Offset _nozzleArtFraction = Offset(0.934, 0.078);

  final AudioPort _audio;
  final Clock _clock;
  final ParentSettingsController _parentSettings;
  final math.Random _random;

  final List<PopUpFire> _activeFires = [];
  final List<({DateTime spawnAt, int? avoidedSlot})> _pendingSpawns = [];
  final StreamController<FireStationEffectEvent> _effectsController =
      StreamController<FireStationEffectEvent>.broadcast(sync: true);

  int _waveExtinguishedCount = 0;
  bool _isCelebrating = false;
  DateTime? _celebrationEndsAt;
  bool _isTruckReacting = false;
  DateTime? _truckReactionEndsAt;
  DateTime? _lastSprayAudioAt;
  bool _wasSleeping;
  bool _nextSleepCueIsChime = false;
  final Map<int, _TrackedPointer> _pointers = {};
  int? _streamPointer;
  Offset? _streamTarget;
  late final List<Hotspot<TownHotspotKind>> _townHotspots;
  DateTime? _lastTickAt;

  /// Fixed virtual landscape viewport size for the World canvas.
  Size get viewportSize => defaultViewportSize;

  /// Anchored center coordinate for the Fire Truck Toy.
  Offset get truckPosition => defaultTruckPosition;

  /// Display size for the anchored Fire Truck Toy.
  Size get truckSize => defaultTruckSize;

  /// Water nozzle on the Fire Truck roof, placed on the truck art as it is
  /// fitted into [truckSize].
  Offset get nozzlePosition {
    final artWidth = math.min(
      truckSize.width,
      truckSize.height * _truckArtAspect,
    );
    final artHeight = artWidth / _truckArtAspect;
    final art = Rect.fromCenter(
      center: truckPosition,
      width: artWidth,
      height: artHeight,
    );
    return Offset(
      art.left + art.width * _nozzleArtFraction.dx,
      art.top + art.height * _nozzleArtFraction.dy,
    );
  }

  /// The Fire Truck's touch area: its display box plus a little padding.
  Rect get truckHitRect => Rect.fromCenter(
    center: truckPosition,
    width: truckSize.width + _truckHitPadding * 2,
    height: truckSize.height + _truckHitPadding * 2,
  );

  /// The clouds, people and cars of the town, each a Hotspot.
  List<Hotspot<TownHotspotKind>> get townHotspots =>
      List.unmodifiable(_townHotspots);

  /// The display and target area of scenic fire slot [slotIndex].
  Rect fireSlotRect(int slotIndex) => Rect.fromCenter(
    center: scenicFireSlots[slotIndex],
    width: fireSlotSize.width,
    height: fireSlotSize.height,
  );

  /// Where the held water stream currently ends, or null when no finger is
  /// spraying.
  ///
  /// With several fingers down, the finger that most recently started or bent
  /// the stream owns it, and lifting that finger ends the stream.
  Offset? get streamTarget => _streamTarget;

  /// All six scenic fire slots in virtual World coordinates.
  List<Offset> get fireSlots => scenicFireSlots;

  /// Currently burning pop-up fires.
  List<PopUpFire> get activeFires => List.unmodifiable(_activeFires);

  /// Number of fires extinguished so far in the current wave.
  int get waveExtinguishedCount => _waveExtinguishedCount;

  /// Whether the end-of-wave water fountain celebration is active.
  bool get isCelebrating => _isCelebrating;

  /// Whether the Fire Truck is currently bouncing with flashing lights.
  bool get isTruckReacting => _isTruckReacting;

  /// Whether Wind-Down sleep mode is currently active.
  bool get isSleeping => _parentSettings.windDownActive;

  /// Whether Quiet Mode is currently enabled.
  bool get isQuietMode => _parentSettings.quietMode;

  /// Broadcast stream of transient visual effects emitted by interactions.
  Stream<FireStationEffectEvent> get effects => _effectsController.stream;

  /// Returns whether scenic slot [slotIndex] currently has an active fire.
  bool isSlotActive(int slotIndex) {
    return _activeFires.any((fire) => fire.slotIndex == slotIndex);
  }

  /// Returns whether [position] falls inside the anchored Fire Truck hit area.
  bool isTruckHit(Offset position) => truckHitRect.contains(position);

  /// Handles a raw canvas pointer down at [position] in virtual World space.
  ///
  /// A touch on the Fire Truck or a town Hotspot reacts at once and only
  /// starts spraying once it moves past [dragThreshold]. A touch anywhere else
  /// starts the held stream immediately with a spray cue, so a quick tap gives
  /// a short burst. During Wind-Down, any touch plays sleepy yawns and chimes
  /// instead.
  void handlePointerDown(int pointer, Offset position) {
    if (isSleeping) {
      _interactDuringSleep(position);
      return;
    }
    if (_pointers.containsKey(pointer)) return;

    final now = _clock.now();
    if (isTruckHit(position)) {
      _pointers[pointer] = _TrackedPointer(downPosition: position);
      _triggerTruckReaction(now);
      return;
    }
    final hotspot = _townHotspotAt(position);
    if (hotspot != null) {
      _pointers[pointer] = _TrackedPointer(
        downPosition: position,
        hotspot: hotspot,
      );
      hotspot.react(now);
      notifyListeners();
      return;
    }
    _pointers[pointer] = _TrackedPointer(downPosition: position);
    _startStream(pointer, position, now);
  }

  Hotspot<TownHotspotKind>? _townHotspotAt(Offset position) {
    for (final hotspot in _townHotspots) {
      if (hotspot.contains(position)) return hotspot;
    }
    return null;
  }

  void _reactToTownHotspot(Hotspot<TownHotspotKind> hotspot) {
    switch (hotspot.kind) {
      case TownHotspotKind.car:
        _audio.play(
          SoundCue.trafficConeBeep,
          intensity: SoundIntensity.standard,
        );
      case TownHotspotKind.cloud:
        _audio.play(SoundCue.cloudPuff, intensity: SoundIntensity.standard);
        _effectsController.add(
          FireStationEffectEvent(
            type: FireStationEffectType.cloudPuff,
            position: hotspot.position,
            subdued: isQuietMode,
          ),
        );
      case TownHotspotKind.person:
        break;
    }
  }

  /// Handles a raw canvas pointer move at [position] in virtual World space.
  ///
  /// A streaming pointer bends the stream to follow the finger. A pointer that
  /// began on a Hotspot turns into a stream once it moves past
  /// [dragThreshold], cancelling that Hotspot's reaction.
  void handlePointerMove(int pointer, Offset position) {
    final tracked = _pointers[pointer];
    if (tracked == null) return;
    final now = _clock.now();

    if (!tracked.isStreaming) {
      final pastThreshold =
          (position - tracked.downPosition).distance > dragThreshold;
      if (!pastThreshold) return;
      final hotspot = tracked.hotspot;
      if (hotspot == null) {
        _cancelTruckReaction();
      } else {
        hotspot.cancelReaction();
      }
      _startStream(pointer, position, now);
      return;
    }

    _streamPointer = pointer;
    _streamTarget = position;
    if (_lastSprayAudioAt == null ||
        now.difference(_lastSprayAudioAt!) >= dragSprayAudioInterval) {
      _playWaterSpray(now);
    }
    _extinguishFiresNear(position, now);
    notifyListeners();
  }

  /// Handles a raw canvas pointer lift at [position] in virtual World space,
  /// ending that pointer's stream.
  void handlePointerUp(int pointer, Offset position) {
    _releasePointer(pointer);
  }

  /// Handles an interrupted pointer, ending that pointer's stream.
  void handlePointerCancel(int pointer) {
    _releasePointer(pointer);
  }

  void _startStream(int pointer, Offset position, DateTime now) {
    _pointers[pointer]!.isStreaming = true;
    _streamPointer = pointer;
    _streamTarget = position;
    _playWaterSpray(now);
    _effectsController.add(
      FireStationEffectEvent(
        type: FireStationEffectType.waterStream,
        position: nozzlePosition,
        targetPosition: position,
      ),
    );

    final extinguished = _extinguishFiresNear(position, now);
    if (!extinguished) {
      _effectsController.add(
        FireStationEffectEvent(
          type: FireStationEffectType.waterSplash,
          position: position,
        ),
      );
    }
    notifyListeners();
  }

  void _releasePointer(int pointer) {
    _pointers.remove(pointer);
    if (_streamPointer != pointer) return;
    _streamPointer = null;
    _streamTarget = null;
    notifyListeners();
  }

  void _cancelTruckReaction() {
    _isTruckReacting = false;
    _truckReactionEndsAt = null;
  }

  void _playWaterSpray(DateTime now) {
    _lastSprayAudioAt = now;
    _audio.play(SoundCue.waterSpray, intensity: SoundIntensity.standard);
  }

  void _interactDuringSleep(Offset position) {
    final cue = _nextSleepCueIsChime
        ? SoundCue.windDownChime
        : SoundCue.windDownYawn;
    _nextSleepCueIsChime = !_nextSleepCueIsChime;
    _audio.play(cue, intensity: SoundIntensity.standard);
    _effectsController.add(
      FireStationEffectEvent(
        type: FireStationEffectType.sleepyZzz,
        position: position,
      ),
    );
  }

  /// Advances timed reactions, spawns, and celebrations against [Clock.now].
  void tick() {
    final now = _clock.now();
    final townStep = _townStepSinceLastTick(now);
    var changed = false;

    if (_isTruckReacting && _isExpired(_truckReactionEndsAt, now)) {
      _isTruckReacting = false;
      _truckReactionEndsAt = null;
      changed = true;
    }

    if (isSleeping) {
      if (changed) notifyListeners();
      return;
    }

    if (townStep > Duration.zero) {
      for (final hotspot in _townHotspots) {
        hotspot.advance(townStep, now);
      }
      changed = true;
    }

    if (_isCelebrating && _isExpired(_celebrationEndsAt, now)) {
      _isCelebrating = false;
      _celebrationEndsAt = null;
      _waveExtinguishedCount = 0;
      _spawnInitialWave(now);
      changed = true;
    } else if (!_isCelebrating && _spawnDueReplacements(now)) {
      changed = true;
    }

    if (!_isCelebrating && _activeFires.isEmpty && _pendingSpawns.isEmpty) {
      _spawnSingleFire(now);
      changed = true;
    }

    if (changed) {
      notifyListeners();
    }
  }

  Duration _townStepSinceLastTick(DateTime now) {
    final last = _lastTickAt;
    _lastTickAt = now;
    if (last == null) return Duration.zero;
    final step = now.difference(last);
    if (step < Duration.zero) return Duration.zero;
    return step > maxTownStep ? maxTownStep : step;
  }

  bool _extinguishFiresNear(Offset position, DateTime now) {
    final hits = _activeFires
        .where((fire) => (fire.position - position).distance <= fireHitRadius)
        .toList();
    if (hits.isEmpty) return false;

    for (final fire in hits) {
      _activeFires.remove(fire);
      _waveExtinguishedCount += 1;
      _effectsController.add(
        FireStationEffectEvent(
          type: FireStationEffectType.fireExtinguished,
          position: fire.position,
          subdued: isQuietMode,
        ),
      );
      if (_waveExtinguishedCount >= waveTarget) {
        _startWaveCelebration(now);
        return true;
      }
      _pendingSpawns.add((
        spawnAt: now.add(replacementSpawnDelay),
        avoidedSlot: fire.slotIndex,
      ));
    }
    return true;
  }

  void _startWaveCelebration(DateTime now) {
    _activeFires.clear();
    _pendingSpawns.clear();
    _isCelebrating = true;
    _celebrationEndsAt = now.add(waveCelebrationDuration);
    _audio.play(SoundCue.windDownChime, intensity: SoundIntensity.standard);
    _audio.play(SoundCue.fireStationEntry, intensity: SoundIntensity.loudAlert);
    _effectsController.add(
      FireStationEffectEvent(
        type: FireStationEffectType.waveCelebration,
        position: nozzlePosition,
        subdued: isQuietMode,
      ),
    );
  }

  bool _spawnDueReplacements(DateTime now) {
    var spawned = false;
    while (_pendingSpawns.isNotEmpty &&
        _isExpired(_pendingSpawns.first.spawnAt, now)) {
      final entry = _pendingSpawns.removeAt(0);
      if (_activeFires.length < maxConcurrentFires) {
        if (_spawnSingleFire(now, avoidedSlot: entry.avoidedSlot)) {
          spawned = true;
        }
      }
    }
    return spawned;
  }

  bool _spawnSingleFire(DateTime now, {int? avoidedSlot}) {
    final occupied = _activeFires.map((f) => f.slotIndex).toSet();
    final openSlots = [
      for (var i = 0; i < scenicFireSlots.length; i++)
        if (!occupied.contains(i)) i,
    ];
    if (openSlots.isEmpty) return false;

    final preferred = avoidedSlot == null
        ? openSlots
        : openSlots.where((slot) => slot != avoidedSlot).toList();
    final pool = preferred.isNotEmpty ? preferred : openSlots;
    final slotIndex = pool[_random.nextInt(pool.length)];
    _activeFires.add(
      PopUpFire(
        slotIndex: slotIndex,
        position: scenicFireSlots[slotIndex],
        spawnedAt: now,
      ),
    );
    return true;
  }

  void _triggerTruckReaction(DateTime now) {
    _isTruckReacting = true;
    _truckReactionEndsAt = now.add(truckReactionDuration);
    _audio.play(SoundCue.fireTruckSiren, intensity: SoundIntensity.loudAlert);
    _effectsController.add(
      FireStationEffectEvent(
        type: FireStationEffectType.fireTruckBounce,
        position: truckPosition,
      ),
    );
    notifyListeners();
  }

  void _spawnInitialWave(DateTime now) {
    const count = maxConcurrentFires;
    final availableIndices = List<int>.generate(
      scenicFireSlots.length,
      (i) => i,
    );
    for (var i = 0; i < count && availableIndices.isNotEmpty; i++) {
      final pick = _random.nextInt(availableIndices.length);
      final slotIndex = availableIndices.removeAt(pick);
      _activeFires.add(
        PopUpFire(
          slotIndex: slotIndex,
          position: scenicFireSlots[slotIndex],
          spawnedAt: now,
        ),
      );
    }
  }

  bool _isExpired(DateTime? deadline, DateTime now) {
    return deadline != null && !now.isBefore(deadline);
  }

  void _handleParentSettingsChanged() {
    final sleepingNow = isSleeping;
    if (sleepingNow == _wasSleeping) return;
    _wasSleeping = sleepingNow;

    if (sleepingNow) {
      _activeFires.clear();
      _pendingSpawns.clear();
      _isCelebrating = false;
      _celebrationEndsAt = null;
      _isTruckReacting = false;
      _truckReactionEndsAt = null;
      _lastSprayAudioAt = null;
      _pointers.clear();
      _streamPointer = null;
      _streamTarget = null;
      for (final hotspot in _townHotspots) {
        hotspot.cancelReaction();
      }
    } else {
      _waveExtinguishedCount = 0;
      _spawnInitialWave(_clock.now());
    }
    notifyListeners();
  }

  @override
  void dispose() {
    _parentSettings.removeListener(_handleParentSettingsChanged);
    _effectsController.close();
    super.dispose();
  }
}

class _TrackedPointer {
  _TrackedPointer({required this.downPosition, this.hotspot});

  final Offset downPosition;
  final Hotspot<TownHotspotKind>? hotspot;
  bool isStreaming = false;
}
