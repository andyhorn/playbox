import 'dart:async';
import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:playbox/controllers/fire_station_hotspots.dart';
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
  fireTruckBounce,
  sleepyZzz,

  /// A tapped cloud puffs.
  cloudPuff,

  /// The hydrant splashes a little fountain.
  hydrantFountain,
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

  /// Origin coordinate in World space.
  final Offset position;

  /// Optional destination coordinate for directional water streams.
  final Offset? targetPosition;

  /// Whether Quiet Mode asks the canvas to soften celebratory sparkles.
  final bool subdued;
}

/// Pure-Dart controller for the Fire Station World.
class FireStationController extends ChangeNotifier {
  /// Creates a Fire Station controller backed by [audio], [clock], and [parentSettings].
  FireStationController({
    required this._audio,
    required this._clock,
    required ParentSettingsController parentSettings,
  }) : _parentSettings = parentSettings,
       _wasSleeping = parentSettings.windDownActive {
    _hotspots = buildStationHotspots(onReact: _reactToHotspot);
    _parentSettings.addListener(_handleParentSettingsChanged);
  }

  /// Virtual size of the camera's view onto the World.
  static const Size defaultViewportSize = Size(1366, 1024);

  /// The whole horizontal World, several viewports wide.
  static const Size worldSize = Size(5464, 1024);

  /// The fire station building at the left end of the World.
  static const Rect stationRect = Rect.fromLTRB(140, 420, 900, 800);

  /// The station's open bay, where the Fire Truck parks.
  static const Rect bayRect = Rect.fromLTRB(260, 540, 780, 800);

  /// The road, running from the station out to the far end of the World.
  static const Rect roadBand = Rect.fromLTRB(0, 800, 5464, 1024);

  /// Center of the Fire Truck Toy, parked in the station's open bay.
  static const Offset defaultTruckPosition = Offset(500, 680);

  /// The World point the camera centres on while it holds on the station.
  static const Offset stationCameraTarget = Offset(683, 512);

  /// Display dimensions for the Fire Truck Toy, about 1.6 times its first
  /// size with the same proportions.
  static const Size defaultTruckSize = Size(416, 246);

  /// Minimum interval between continuous water-spray audio cues while dragging.
  static const Duration dragSprayAudioInterval = Duration(milliseconds: 250);

  /// Duration the Fire Truck flashes lights and bounces after a tap.
  static const Duration truckReactionDuration = Duration(milliseconds: 1600);

  /// Distance a touch must travel from where it landed before a Hotspot
  /// touch becomes a water stream.
  static const double dragThreshold = 12.0;

  static const double _truckHitPadding = 20.0;

  static const double _truckArtAspect = 640 / 450;

  static const Offset _nozzleArtFraction = Offset(0.934, 0.078);

  final AudioPort _audio;
  final Clock _clock;
  final ParentSettingsController _parentSettings;

  final StreamController<FireStationEffectEvent> _effectsController =
      StreamController<FireStationEffectEvent>.broadcast(sync: true);

  bool _isTruckReacting = false;
  DateTime? _truckReactionEndsAt;
  DateTime? _lastSprayAudioAt;
  bool _wasSleeping;
  bool _nextSleepCueIsChime = false;
  final Map<int, _TrackedPointer> _pointers = {};
  int? _streamPointer;
  Offset? _streamTarget;
  late final List<Hotspot<StationHotspotKind>> _hotspots;

  /// Virtual size of the camera's view onto the World.
  Size get viewportSize => defaultViewportSize;

  /// The World point the camera centres on.
  Offset get cameraTarget => stationCameraTarget;

  /// The part of the World the camera shows.
  Rect get cameraView => Rect.fromCenter(
    center: cameraTarget,
    width: viewportSize.width,
    height: viewportSize.height,
  );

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

  /// The Fire Station's Hotspots.
  List<Hotspot<StationHotspotKind>> get hotspots =>
      List.unmodifiable(_hotspots);

  /// Where the held water stream currently ends, or null when no finger is
  /// spraying.
  ///
  /// With several fingers down, the finger that most recently started or bent
  /// the stream owns it, and lifting that finger ends the stream.
  Offset? get streamTarget => _streamTarget;

  /// Whether the Fire Truck is currently bouncing with flashing lights.
  bool get isTruckReacting => _isTruckReacting;

  /// Whether Wind-Down sleep mode is currently active.
  bool get isSleeping => _parentSettings.windDownActive;

  /// Whether Quiet Mode is currently enabled.
  bool get isQuietMode => _parentSettings.quietMode;

  /// Broadcast stream of transient visual effects emitted by interactions.
  Stream<FireStationEffectEvent> get effects => _effectsController.stream;

  /// Returns whether [position] falls inside the anchored Fire Truck hit area.
  bool isTruckHit(Offset position) => truckHitRect.contains(position);

  /// Handles a raw canvas pointer down at [position] in World space.
  ///
  /// A touch on the Fire Truck or a Hotspot reacts at once and only starts
  /// spraying once it moves past [dragThreshold]. A touch anywhere else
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
    final hotspot = _hotspotAt(position);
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

  Hotspot<StationHotspotKind>? _hotspotAt(Offset position) {
    for (final hotspot in _hotspots) {
      if (hotspot.contains(position)) return hotspot;
    }
    return null;
  }

  void _reactToHotspot(Hotspot<StationHotspotKind> hotspot) {
    switch (hotspot.kind) {
      case StationHotspotKind.cloud:
        _audio.play(SoundCue.cloudPuff, intensity: SoundIntensity.standard);
        _effectsController.add(
          FireStationEffectEvent(
            type: FireStationEffectType.cloudPuff,
            position: hotspot.position,
            subdued: isQuietMode,
          ),
        );
      case StationHotspotKind.hydrant:
        _audio.play(SoundCue.hydrantSplash, intensity: SoundIntensity.standard);
        _effectsController.add(
          FireStationEffectEvent(
            type: FireStationEffectType.hydrantFountain,
            position: hotspot.position,
            subdued: isQuietMode,
          ),
        );
    }
  }

  /// Handles a raw canvas pointer move at [position] in World space.
  ///
  /// A streaming pointer bends the stream to follow the finger. A pointer that
  /// began on a Hotspot turns into a stream once it moves past
  /// [dragThreshold], cancelling that Hotspot's reaction. A stream that lands
  /// on a Hotspot that is not already reacting makes it react, except the
  /// Hotspot the touch began on, until the stream has left it.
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
    _sprayHotspotAt(tracked, position, now);
    notifyListeners();
  }

  void _sprayHotspotAt(_TrackedPointer tracked, Offset position, DateTime now) {
    final touchStart = tracked.sprayExempt;
    if (touchStart != null && !touchStart.contains(position)) {
      tracked.sprayExempt = null;
    }
    final hotspot = _hotspotAt(position);
    if (hotspot == null ||
        hotspot == tracked.sprayExempt ||
        hotspot.isReacting) {
      return;
    }
    hotspot.react(now);
  }

  /// Handles a raw canvas pointer lift at [position] in World space, ending
  /// that pointer's stream.
  void handlePointerUp(int pointer, Offset position) {
    _releasePointer(pointer);
  }

  /// Handles an interrupted pointer, ending that pointer's stream.
  void handlePointerCancel(int pointer) {
    _releasePointer(pointer);
  }

  void _startStream(int pointer, Offset position, DateTime now) {
    final tracked = _pointers[pointer]!..isStreaming = true;
    _streamPointer = pointer;
    _streamTarget = position;
    _playWaterSpray(now);
    _effectsController
      ..add(
        FireStationEffectEvent(
          type: FireStationEffectType.waterStream,
          position: nozzlePosition,
          targetPosition: position,
        ),
      )
      ..add(
        FireStationEffectEvent(
          type: FireStationEffectType.waterSplash,
          position: position,
        ),
      );
    _sprayHotspotAt(tracked, position, now);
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

  /// Ends timed reactions against [Clock.now].
  void tick() {
    final now = _clock.now();
    var changed = false;

    if (_isTruckReacting && _isExpired(_truckReactionEndsAt, now)) {
      _isTruckReacting = false;
      _truckReactionEndsAt = null;
      changed = true;
    }

    if (!isSleeping) {
      for (final hotspot in _hotspots) {
        hotspot.advance(Duration.zero, now);
      }
    }

    if (changed) notifyListeners();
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

  bool _isExpired(DateTime? deadline, DateTime now) {
    return deadline != null && !now.isBefore(deadline);
  }

  void _handleParentSettingsChanged() {
    final sleepingNow = isSleeping;
    if (sleepingNow == _wasSleeping) return;
    _wasSleeping = sleepingNow;

    if (sleepingNow) {
      _isTruckReacting = false;
      _truckReactionEndsAt = null;
      _lastSprayAudioAt = null;
      _pointers.clear();
      _streamPointer = null;
      _streamTarget = null;
      for (final hotspot in _hotspots) {
        hotspot.cancelReaction();
      }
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
  _TrackedPointer({required this.downPosition, this.hotspot})
    : sprayExempt = hotspot;

  final Offset downPosition;
  final Hotspot<StationHotspotKind>? hotspot;
  Hotspot<StationHotspotKind>? sprayExempt;
  bool isStreaming = false;
}
