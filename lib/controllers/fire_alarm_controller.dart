import 'dart:async';
import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:playbox/controllers/fire_alarm_tuning.dart';
import 'package:playbox/controllers/parent_settings_controller.dart';
import 'package:playbox/ports/audio_port.dart';
import 'package:playbox/ports/clock.dart';
import 'package:playbox/worlds/fire_alarm_scenes.dart';

/// Visual effect types emitted by [FireAlarmController] for the Flame canvas.
enum FireAlarmEffectType {
  /// Water arcing from the nozzle to a finger.
  waterStream,

  /// A small puff of water where nothing was hit.
  waterSplash,

  /// A fire was touched but is still burning.
  fireHit,

  /// A fire went out.
  fireExtinguished,

  /// The Fire Truck bounces after a tap.
  fireTruckBounce,

  /// The send-off after an Alarm's last fire.
  alarmCelebration,

  /// A sleepy Zzz during Wind-Down.
  sleepyZzz,
}

/// Transient visual effect event emitted by [FireAlarmController].
class FireAlarmEffectEvent {
  /// Creates an effect event at [position].
  const FireAlarmEffectEvent({
    required this.type,
    required this.position,
    this.targetPosition,
    this.big = false,
    this.variant = 0,
    this.subdued = false,
  });

  /// Kind of visual effect to spawn.
  final FireAlarmEffectType type;

  /// Origin coordinate in virtual World space.
  final Offset position;

  /// Optional destination for water streams.
  final Offset? targetPosition;

  /// Whether the effect belongs to a big fire.
  final bool big;

  /// Which send-off to show for [FireAlarmEffectType.alarmCelebration].
  final int variant;

  /// Whether Quiet Mode asks the canvas to soften sparkles.
  final bool subdued;
}

/// A burning fire on one of the scene's anchor points.
class AlarmFire {
  /// Creates a fire at anchor [slotIndex] and [position].
  AlarmFire({
    required this.slotIndex,
    required this.position,
    required this.spawnedAt,
    this.isBig = false,
    this.touchesNeeded = 1,
    this.hitPadding = 0,
  });

  /// Index into [FireAlarmController.fireSlots].
  final int slotIndex;

  /// Center coordinate in virtual World space.
  final Offset position;

  /// Timestamp when this fire appeared.
  final DateTime spawnedAt;

  /// Whether this is the alarm's big fire.
  final bool isBig;

  /// Touches it takes to put this fire out.
  final int touchesNeeded;

  /// Extra reach from the scene definition.
  final double hitPadding;

  /// Touches taken so far.
  int touches = 0;

  /// How far from [position] a finger still touches this fire.
  double get reach =>
      (isBig
          ? FireAlarmTuning.bigFireHitRadius
          : FireAlarmTuning.fireHitRadius) +
      hitPadding;

  /// Current sprite scale; a big fire shrinks a little with each touch.
  double get scale => isBig
      ? FireAlarmTuning.bigFireScale *
            (1 - FireAlarmTuning.bigFireShrinkPerTouch * touches)
      : 1.0;
}

/// Pure-Dart controller for one Alarm at a time in the Fire Station.
///
/// It never starts an Alarm on its own; [startAlarm] does.
class FireAlarmController extends ChangeNotifier {
  /// Creates a controller backed by [audio], [clock] and [parentSettings].
  FireAlarmController({
    required this._audio,
    required this._clock,
    required ParentSettingsController parentSettings,
    math.Random? random,
    this.onAlarmCompleted,
  }) : _parentSettings = parentSettings,
       _random = random ?? math.Random(),
       _wasSleeping = parentSettings.windDownActive {
    _parentSettings.addListener(_handleParentSettingsChanged);
  }

  /// Fixed virtual landscape viewport size for the Fire Alarm canvas.
  static const Size defaultViewportSize = Size(1366, 1024);

  /// Anchored center coordinate for the Fire Truck Toy during an Alarm.
  static const Offset parkedTruckPosition = Offset(230, 820);

  /// Display dimensions for the Fire Truck Toy.
  static const Size defaultTruckSize = Size(260, 154);

  /// Roof nozzle origin relative to the truck's center.
  static const Offset nozzleOffset = Offset(95, -65);

  /// Duration of the end-of-alarm celebration.
  static const Duration celebrationDuration = Duration(milliseconds: 1200);

  /// Duration the Fire Truck flashes lights and bounces after a tap.
  static const Duration truckReactionDuration = Duration(milliseconds: 1600);

  static const double _truckHitPadding = 20.0;

  /// Called once per finished alarm with its number, size and big-fire flag.
  final void Function(int alarm, int size, bool big)? onAlarmCompleted;

  final AudioPort _audio;
  final Clock _clock;
  final ParentSettingsController _parentSettings;
  final math.Random _random;

  final List<AlarmFire> _activeFires = [];
  final List<({DateTime spawnAt, int? avoidedSlot})> _pendingSpawns = [];
  final StreamController<FireAlarmEffectEvent> _effectsController =
      StreamController<FireAlarmEffectEvent>.broadcast(sync: true);

  final Map<int, Offset> _previousPoints = {};
  final Map<int, Offset> _landingPoints = {};
  final Map<int, Set<AlarmFire>> _contacts = {};
  final Set<int> _truckOriginPointers = {};

  FireAlarmSceneDefinition _sceneDefinition =
      fireAlarmSceneDefinitions[FireAlarmScene.cottage]!;
  FireAlarmScene _scene = FireAlarmScene.cottage;
  bool _alarmActive = false;
  int _alarmSize = 0;
  int _spawnedCount = 0;
  int _extinguishedCount = 0;
  bool _alarmHasBig = false;
  int _alarmsCompleted = 0;

  bool _isCelebrating = false;
  DateTime? _celebrationEndsAt;
  bool _isTruckReacting = false;
  DateTime? _truckReactionEndsAt;
  DateTime? _lastSprayAudioAt;
  DateTime? _lastSirenAt;
  bool _wasSleeping;
  bool _nextSleepCueIsChime = false;

  /// Fixed virtual landscape viewport size for the World canvas.
  Size get viewportSize => defaultViewportSize;

  /// Display size for the Fire Truck Toy.
  Size get truckSize => defaultTruckSize;

  /// Center of the Fire Truck, which stays parked during an Alarm.
  Offset get truckPosition => parkedTruckPosition;

  /// Roof nozzle origin; it travels with the truck.
  Offset get nozzlePosition => truckPosition + nozzleOffset;

  /// The scene of the current or most recent Alarm.
  FireAlarmScene get scene => _scene;

  /// Fire anchor points of the current scene in virtual World coordinates.
  List<Offset> get fireSlots => _sceneDefinition.anchors;

  /// Currently burning fires.
  List<AlarmFire> get activeFires => List.unmodifiable(_activeFires);

  /// Fires put out so far in the current alarm.
  int get alarmExtinguishedCount => _extinguishedCount;

  /// Total fires to put out in the current alarm.
  int get alarmSize => _alarmSize;

  /// Whether the current alarm's last fire is big.
  bool get alarmHasBig => _alarmHasBig;

  /// Alarms finished since launch.
  int get alarmsCompleted => _alarmsCompleted;

  /// Whether an alarm is running: fires may be burning or about to appear.
  bool get isAlarmActive => _alarmActive;

  /// Whether the celebration is showing.
  bool get isCelebrating => _isCelebrating;

  /// Whether the Fire Truck is bouncing with flashing lights.
  bool get isTruckReacting => _isTruckReacting;

  /// Whether Wind-Down sleep mode is currently active.
  bool get isSleeping => _parentSettings.windDownActive;

  /// Whether Quiet Mode is currently enabled.
  bool get isQuietMode => _parentSettings.quietMode;

  /// Broadcast stream of transient visual effects.
  Stream<FireAlarmEffectEvent> get effects => _effectsController.stream;

  /// Returns the fire burning on anchor [slotIndex], if any.
  AlarmFire? fireAtSlot(int slotIndex) {
    for (final fire in _activeFires) {
      if (fire.slotIndex == slotIndex) return fire;
    }
    return null;
  }

  /// Returns whether [position] falls inside the parked Fire Truck.
  bool isTruckHit(Offset position) {
    final hitRect = Rect.fromCenter(
      center: truckPosition,
      width: truckSize.width + _truckHitPadding * 2,
      height: truckSize.height + _truckHitPadding * 2,
    );
    return hitRect.contains(position);
  }

  /// Starts an alarm of [size] fires in [scene], the last of them big if
  /// [bigFire]. Ignored while an alarm runs or during Wind-Down.
  void startAlarm({
    required int size,
    required bool bigFire,
    required FireAlarmScene scene,
  }) {
    if (_alarmActive || isSleeping) return;
    _scene = scene;
    _sceneDefinition = fireAlarmSceneDefinitions[scene]!;
    _alarmActive = true;
    _alarmSize = size;
    _alarmHasBig = bigFire;
    _spawnedCount = 0;
    _extinguishedCount = 0;
    final now = _clock.now();
    final wanted = 2 + _random.nextInt(2);
    for (var i = 0; i < wanted; i++) {
      _spawnFire(now);
    }
    notifyListeners();
  }

  /// Handles finger [pointer] landing at [position] in virtual World space.
  void handlePointerDown(int pointer, Offset position) {
    if (isSleeping) {
      _interactDuringSleep(position);
      return;
    }
    final now = _clock.now();
    _previousPoints[pointer] = position;
    _landingPoints[pointer] = position;
    _contacts.remove(pointer);

    if (isTruckHit(position)) {
      _truckOriginPointers.add(pointer);
      _triggerTruckReaction(now);
      return;
    }

    _showWater(position, now);
    final inReach = _firesWithinReach(position);
    if (inReach.isEmpty) {
      _emitSplash(position);
      return;
    }

    final nearest = _nearest(inReach, position);
    final touched = nearest.isBig ? [nearest] : inReach;
    _contacts[pointer] = touched.toSet();
    for (final fire in touched) {
      _touchFire(fire, now);
    }
  }

  /// Handles finger [pointer] sliding to [position] in virtual World space.
  void handlePointerMove(int pointer, Offset position) {
    if (isSleeping) return;
    final previous = _previousPoints[pointer];
    if (previous == null) return;
    if (_truckOriginPointers.contains(pointer)) {
      if (isTruckHit(position)) return;
      _truckOriginPointers.remove(pointer);
    }
    final landing = _landingPoints[pointer];
    if (landing != null) {
      final slid = (position - landing).distance;
      if (slid < FireAlarmTuning.dragSlop) return;
      _landingPoints.remove(pointer);
    }
    _previousPoints[pointer] = position;

    final now = _clock.now();
    _showWater(position, now);

    final crossed = {
      for (final fire in _activeFires)
        if (_distanceToSegment(fire.position, previous, position) <= fire.reach)
          fire,
    };
    final alreadyUnderFinger = _contacts[pointer] ?? const <AlarmFire>{};
    final newlyCrossed = crossed.difference(alreadyUnderFinger);
    _contacts[pointer] = crossed;
    for (final fire in newlyCrossed) {
      _touchFire(fire, now);
    }
  }

  /// Handles finger [pointer] lifting or being cancelled.
  void handlePointerUp(int pointer) {
    _previousPoints.remove(pointer);
    _landingPoints.remove(pointer);
    _contacts.remove(pointer);
    _truckOriginPointers.remove(pointer);
  }

  /// Forgets every finger in progress.
  void clearPointers() {
    _previousPoints.clear();
    _landingPoints.clear();
    _contacts.clear();
    _truckOriginPointers.clear();
  }

  /// Plays the siren cue through the shared guard.
  void playSiren() => _playSiren(_clock.now());

  /// Shows a small puff of water at [position].
  void showPuff(Offset position) => _emitSplash(position);

  /// Advances timed reactions, spawns and celebrations against [Clock.now].
  void tick() {
    final now = _clock.now();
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

    if (_isCelebrating && _isExpired(_celebrationEndsAt, now)) {
      _isCelebrating = false;
      _celebrationEndsAt = null;
      changed = true;
    }

    if (_alarmActive) {
      if (_spawnDueReplacements(now)) changed = true;
      final boardEmpty = _activeFires.isEmpty && _pendingSpawns.isEmpty;
      if (boardEmpty && _spawnFire(now)) changed = true;
    }

    if (changed) notifyListeners();
  }

  void _emit(
    FireAlarmEffectType type,
    Offset position, {
    Offset? targetPosition,
    bool big = false,
    int variant = 0,
  }) {
    _effectsController.add(
      FireAlarmEffectEvent(
        type: type,
        position: position,
        targetPosition: targetPosition,
        big: big,
        variant: variant,
        subdued: isQuietMode,
      ),
    );
  }

  void _emitSplash(Offset position) {
    _emit(FireAlarmEffectType.waterSplash, position);
  }

  void _interactDuringSleep(Offset position) {
    final cue = _nextSleepCueIsChime
        ? SoundCue.windDownChime
        : SoundCue.windDownYawn;
    _nextSleepCueIsChime = !_nextSleepCueIsChime;
    _audio.play(cue, intensity: SoundIntensity.standard);
    _emit(FireAlarmEffectType.sleepyZzz, position);
  }

  void _showWater(Offset target, DateTime now) {
    _emit(
      FireAlarmEffectType.waterStream,
      nozzlePosition,
      targetPosition: target,
    );
    final last = _lastSprayAudioAt;
    final interval = Duration(
      milliseconds: FireAlarmTuning.sprayAudioIntervalMillis,
    );
    if (last == null || now.difference(last) >= interval) {
      _lastSprayAudioAt = now;
      _audio.play(SoundCue.waterSpray, intensity: SoundIntensity.standard);
    }
  }

  List<AlarmFire> _firesWithinReach(Offset point) => [
    for (final fire in _activeFires)
      if ((fire.position - point).distance <= fire.reach) fire,
  ];

  AlarmFire _nearest(List<AlarmFire> fires, Offset point) {
    double distanceTo(AlarmFire fire) => (fire.position - point).distance;
    return fires.reduce((a, b) => distanceTo(b) < distanceTo(a) ? b : a);
  }

  void _touchFire(AlarmFire fire, DateTime now) {
    if (!_activeFires.contains(fire)) return;
    fire.touches += 1;
    if (fire.touches < fire.touchesNeeded) {
      _emit(FireAlarmEffectType.fireHit, fire.position, big: fire.isBig);
      _audio.play(SoundCue.fireBigHit, intensity: SoundIntensity.standard);
      notifyListeners();
      return;
    }
    _extinguish(fire, now);
  }

  void _extinguish(AlarmFire fire, DateTime now) {
    _activeFires.remove(fire);
    _extinguishedCount += 1;
    _emit(FireAlarmEffectType.fireExtinguished, fire.position, big: fire.isBig);
    _audio.play(SoundCue.fireOut, intensity: SoundIntensity.standard);
    if (_extinguishedCount >= _alarmSize) {
      _completeAlarm(now);
    } else if (_spawnedCount + _pendingSpawns.length < _alarmSize) {
      _pendingSpawns.add((
        spawnAt: now.add(_replacementDelay()),
        avoidedSlot: fire.slotIndex,
      ));
    }
    notifyListeners();
  }

  Duration _replacementDelay() {
    const low = FireAlarmTuning.replacementDelayMinSeconds;
    const high = FireAlarmTuning.replacementDelayMaxSeconds;
    final seconds = low + _random.nextDouble() * (high - low);
    return Duration(milliseconds: (seconds * 1000).round());
  }

  void _completeAlarm(DateTime now) {
    final size = _alarmSize;
    final hadBig = _alarmHasBig;
    _activeFires.clear();
    _pendingSpawns.clear();
    _contacts.clear();
    _alarmActive = false;
    _alarmHasBig = false;
    _alarmsCompleted += 1;
    _isCelebrating = true;
    _celebrationEndsAt = now.add(celebrationDuration);

    final variant = (_alarmsCompleted - 1) % 3;
    _audio.play(SoundCue.celebrationFanfare, intensity: SoundIntensity.loudAlert);
    _emit(
      FireAlarmEffectType.alarmCelebration,
      nozzlePosition,
      variant: variant,
    );
    onAlarmCompleted?.call(_alarmsCompleted, size, hadBig);
  }

  bool _spawnDueReplacements(DateTime now) {
    var spawned = false;
    while (_pendingSpawns.isNotEmpty &&
        _isExpired(_pendingSpawns.first.spawnAt, now)) {
      final entry = _pendingSpawns.first;
      if (!_spawnFire(now, avoidedSlot: entry.avoidedSlot)) break;
      _pendingSpawns.removeAt(0);
      spawned = true;
    }
    return spawned;
  }

  bool _spawnFire(DateTime now, {int? avoidedSlot}) {
    if (!_alarmActive) return false;
    if (_activeFires.length >= FireAlarmTuning.maxConcurrentFires) return false;
    if (_spawnedCount >= _alarmSize) return false;

    final anchors = _sceneDefinition.anchors;
    final occupied = _activeFires.map((f) => f.slotIndex).toSet();
    final openSlots = [
      for (var i = 0; i < anchors.length; i++)
        if (!occupied.contains(i)) i,
    ];
    if (openSlots.isEmpty) return false;

    final preferred = avoidedSlot == null
        ? openSlots
        : openSlots.where((slot) => slot != avoidedSlot).toList();
    final pool = preferred.isNotEmpty ? preferred : openSlots;
    final slotIndex = pool[_random.nextInt(pool.length)];
    final isBig = _alarmHasBig && _spawnedCount == _alarmSize - 1;
    _spawnedCount += 1;
    _activeFires.add(
      AlarmFire(
        slotIndex: slotIndex,
        position: anchors[slotIndex],
        spawnedAt: now,
        isBig: isBig,
        touchesNeeded: isBig ? FireAlarmTuning.bigFireTouches : 1,
        hitPadding: _sceneDefinition.hitPadding,
      ),
    );
    return true;
  }

  void _triggerTruckReaction(DateTime now) {
    _isTruckReacting = true;
    _truckReactionEndsAt = now.add(truckReactionDuration);
    _playSiren(now);
    _emit(FireAlarmEffectType.fireTruckBounce, truckPosition);
    notifyListeners();
  }

  void _playSiren(DateTime now) {
    final last = _lastSirenAt;
    final guard = Duration(milliseconds: FireAlarmTuning.sirenGuardMillis);
    if (last != null && now.difference(last) < guard) return;
    _lastSirenAt = now;
    _audio.play(SoundCue.fireTruckSiren, intensity: SoundIntensity.loudAlert);
  }

  bool _isExpired(DateTime? deadline, DateTime now) {
    return deadline != null && !now.isBefore(deadline);
  }

  void _handleParentSettingsChanged() {
    final sleepingNow = isSleeping;
    if (sleepingNow == _wasSleeping) return;
    _wasSleeping = sleepingNow;
    if (sleepingNow) _clearForSleep();
    notifyListeners();
  }

  void _clearForSleep() {
    _activeFires.clear();
    _pendingSpawns.clear();
    clearPointers();
    _alarmActive = false;
    _alarmHasBig = false;
    _isCelebrating = false;
    _celebrationEndsAt = null;
    _isTruckReacting = false;
    _truckReactionEndsAt = null;
    _lastSprayAudioAt = null;
  }

  @override
  void dispose() {
    _parentSettings.removeListener(_handleParentSettingsChanged);
    _effectsController.close();
    super.dispose();
  }
}

double _distanceToSegment(Offset point, Offset start, Offset end) {
  final segment = end - start;
  final lengthSquared = segment.distanceSquared;
  if (lengthSquared == 0) return (point - start).distance;
  final fromStart = point - start;
  final along =
      (fromStart.dx * segment.dx + fromStart.dy * segment.dy) / lengthSquared;
  final closest = start + segment * along.clamp(0.0, 1.0);
  return (point - closest).distance;
}
