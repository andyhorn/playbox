import 'dart:math' as math;
import 'dart:ui';

import 'package:playbox/controllers/fire_alarm_controller.dart';
import 'package:playbox/controllers/fire_alarm_tuning.dart';
import 'package:playbox/controllers/parent_settings_controller.dart';
import 'package:playbox/ports/audio_port.dart';
import 'package:playbox/ports/clock.dart';
import 'package:playbox/worlds/fire_alarm_scenes.dart';

/// Where the Fire Station is in its map, drive, Alarm and send-off loop.
enum FireMapPhase {
  /// The town map with Alarm pins.
  map,

  /// The Fire Truck is driving to a pin.
  driving,

  /// Fires are burning.
  alarm,

  /// The send-off after the last fire.
  celebrating,
}

/// How big an Alarm a pin starts, rolled once when the pin appears.
enum FireSeverity {
  /// Three fires, no big fire.
  small,

  /// Four or five fires, sometimes with a big fire.
  medium,

  /// Six fires, always with a big fire.
  big,
}

/// Where things sit on the town map, in the 1366x1024 stage.
///
/// Injectable so the painted map can move the station, spots and routes.
class FireMapLayout {
  /// Creates a layout; [routes] holds one road route per entry of [pinSpots].
  const FireMapLayout({
    required this.stationPosition,
    required this.pinSpots,
    required this.routes,
  });

  /// The painted town map, measured from `fire_station_map.png`.
  static const FireMapLayout standard = FireMapLayout(
    stationPosition: Offset(240, 835),
    pinSpots: [
      Offset(300, 320),
      Offset(700, 320),
      Offset(1050, 330),
      Offset(700, 670),
      Offset(1040, 670),
    ],
    routes: [
      [
        Offset(240, 835),
        Offset(440, 850),
        Offset(500, 850),
        Offset(500, 515),
        Offset(300, 512),
      ],
      [
        Offset(240, 835),
        Offset(440, 850),
        Offset(500, 850),
        Offset(500, 515),
        Offset(700, 512),
      ],
      [
        Offset(240, 835),
        Offset(440, 850),
        Offset(870, 848),
        Offset(870, 515),
        Offset(1050, 512),
      ],
      [Offset(240, 835), Offset(440, 850), Offset(700, 848)],
      [Offset(240, 835), Offset(440, 850), Offset(1040, 848)],
    ],
  );

  /// Where the Fire Station stands and the truck waits on the map.
  final Offset stationPosition;

  /// The fixed places a pin can appear.
  final List<Offset> pinSpots;

  /// Road waypoints the truck follows from the station to each pin spot, one
  /// route per entry of [pinSpots] in the same order.
  final List<List<Offset>> routes;
}

/// A fire marked on the map at one of the layout's pin spots.
class FirePin {
  /// Creates a pin at [spot] and [position] with [severity] and [scene].
  const FirePin({
    required this.spot,
    required this.position,
    required this.severity,
    required this.scene,
  });

  /// Index into [FireMapLayout.pinSpots].
  final int spot;

  /// Where the pin sits on the map.
  final Offset position;

  /// How big an alarm this pin starts.
  final FireSeverity severity;

  /// The backdrop the alarm plays in.
  final FireAlarmScene scene;
}

/// Owns the map, drive, alarm and celebration loop of the Fire Station.
class FireMapFlow {
  /// Creates a flow that runs its own [controller].
  FireMapFlow({
    required AudioPort audio,
    required Clock clock,
    required ParentSettingsController parentSettings,
    math.Random? random,
    this.layout = FireMapLayout.standard,
    this.onAlarmCompleted,
  }) : _clock = clock,
       _parentSettings = parentSettings,
       _random = random ?? math.Random(),
       _wasSleeping = parentSettings.windDownActive,
       assert(
         layout.routes.length == layout.pinSpots.length,
         'Every pin spot needs one route.',
       ),
       assert(
         layout.pinSpots.length >= FireAlarmTuning.mapPinCount,
         'The map needs at least as many spots as pins.',
       ) {
    controller = FireAlarmController(
      audio: audio,
      clock: clock,
      parentSettings: parentSettings,
      random: _random,
      onAlarmCompleted: _handleCompleted,
    );
    _parentSettings.addListener(_handleParentSettingsChanged);
    if (!_wasSleeping) _fillPins();
  }

  /// Where things sit on the map.
  final FireMapLayout layout;

  /// Called with the finished alarm's number, size, big-fire flag and severity.
  final void Function(int alarm, int size, bool big, FireSeverity severity)?
  onAlarmCompleted;

  /// The controller that runs each alarm.
  late final FireAlarmController controller;

  final Clock _clock;
  final ParentSettingsController _parentSettings;
  final math.Random _random;

  final List<FirePin> _pins = [];
  final Set<int> _alarmPointers = {};

  bool _wasSleeping;
  FireMapPhase _phase = FireMapPhase.map;
  FirePin? _activePin;
  FireSeverity? _currentSeverity;
  DateTime _driveStartedAt = DateTime.fromMillisecondsSinceEpoch(0);
  DateTime? _celebrationEndsAt;

  /// Where the loop is now.
  FireMapPhase get phase => _phase;

  /// Pins waiting on the map; empty during Wind-Down.
  List<FirePin> get pins => List.unmodifiable(_pins);

  /// Severity of the alarm running or just finished, if any.
  FireSeverity? get currentSeverity => _currentSeverity;

  /// Fraction of the drive done, from 0 to 1.
  double get driveProgress {
    if (_phase != FireMapPhase.driving) return 0;
    final elapsed = _clock.now().difference(_driveStartedAt);
    final total = Duration(
      milliseconds: (FireAlarmTuning.mapDriveSeconds * 1000).round(),
    );
    return (elapsed.inMicroseconds / total.inMicroseconds).clamp(0.0, 1.0);
  }

  /// Where the truck is on the map: at the station unless it is driving.
  Offset get truckMapPosition {
    final pin = _activePin;
    if (_phase != FireMapPhase.driving || pin == null) {
      return layout.stationPosition;
    }
    final linear = driveProgress;
    final eased = linear * linear * (3 - 2 * linear);
    return _alongRoute(layout.routes[pin.spot], eased);
  }

  /// Advances the controller and the loop.
  void tick() {
    controller.tick();
    final now = _clock.now();
    switch (_phase) {
      case FireMapPhase.driving:
        if (driveProgress >= 1) _beginAlarm();
      case FireMapPhase.celebrating:
        final ends = _celebrationEndsAt;
        if (ends != null && !now.isBefore(ends)) _returnToMap();
      case FireMapPhase.map:
      case FireMapPhase.alarm:
        break;
    }
  }

  /// Handles finger [pointer] landing at [position] in stage space.
  void handlePointerDown(int pointer, Offset position) {
    if (controller.isSleeping) {
      controller.handlePointerDown(pointer, position);
      return;
    }
    switch (_phase) {
      case FireMapPhase.map:
        final pin = _pinAt(position);
        if (pin == null) {
          controller.showPuff(position);
        } else {
          _startDrive(pin);
        }
      case FireMapPhase.driving:
        _beginAlarm();
      case FireMapPhase.alarm:
      case FireMapPhase.celebrating:
        _alarmPointers.add(pointer);
        controller.handlePointerDown(pointer, position);
    }
  }

  /// Handles finger [pointer] sliding to [position] in stage space.
  void handlePointerMove(int pointer, Offset position) {
    if (!_alarmPointers.contains(pointer)) return;
    controller.handlePointerMove(pointer, position);
  }

  /// Handles finger [pointer] lifting or being cancelled.
  void handlePointerUp(int pointer) {
    if (!_alarmPointers.remove(pointer)) return;
    controller.handlePointerUp(pointer);
  }

  /// Releases the controller and stops listening to parent settings.
  void dispose() {
    _parentSettings.removeListener(_handleParentSettingsChanged);
    controller.dispose();
  }

  FirePin? _pinAt(Offset position) {
    FirePin? nearest;
    var nearestDistance = FireAlarmTuning.pinHitRadius;
    for (final pin in _pins) {
      final distance = (pin.position - position).distance;
      if (distance <= nearestDistance) {
        nearest = pin;
        nearestDistance = distance;
      }
    }
    return nearest;
  }

  void _enter(FireMapPhase phase) {
    _phase = phase;
    _alarmPointers.clear();
    controller.clearPointers();
  }

  void _startDrive(FirePin pin) {
    _activePin = pin;
    _driveStartedAt = _clock.now();
    _enter(FireMapPhase.driving);
    controller.playSiren();
  }

  void _beginAlarm() {
    final pin = _activePin;
    if (pin == null) return;
    _enter(FireMapPhase.alarm);
    _currentSeverity = pin.severity;
    final (:size, :bigFire) = _alarmFor(pin.severity);
    controller.startAlarm(size: size, bigFire: bigFire, scene: pin.scene);
  }

  ({int size, bool bigFire}) _alarmFor(FireSeverity severity) {
    switch (severity) {
      case FireSeverity.small:
        return (size: FireAlarmTuning.smallAlarmSize, bigFire: false);
      case FireSeverity.medium:
        const low = FireAlarmTuning.mediumAlarmSizeMin;
        const choices = FireAlarmTuning.mediumAlarmSizeMax - low + 1;
        final size = low + _random.nextInt(choices);
        final bigFire =
            _random.nextDouble() < FireAlarmTuning.mediumBigFireChance;
        return (size: size, bigFire: bigFire);
      case FireSeverity.big:
        return (size: FireAlarmTuning.bigAlarmSize, bigFire: true);
    }
  }

  void _handleCompleted(int alarm, int size, bool big) {
    _celebrationEndsAt = _clock.now().add(
      FireAlarmController.celebrationDuration,
    );
    _enter(FireMapPhase.celebrating);
    onAlarmCompleted?.call(
      alarm,
      size,
      big,
      _currentSeverity ?? FireSeverity.small,
    );
  }

  void _returnToMap() {
    final cleared = _activePin;
    _activePin = null;
    _celebrationEndsAt = null;
    if (cleared != null) _pins.remove(cleared);
    _addPin(avoidSpot: cleared?.spot);
    _enter(FireMapPhase.map);
  }

  void _handleParentSettingsChanged() {
    final sleepingNow = controller.isSleeping;
    if (sleepingNow == _wasSleeping) return;
    _wasSleeping = sleepingNow;
    if (sleepingNow) {
      _pins.clear();
      _activePin = null;
      _currentSeverity = null;
      _celebrationEndsAt = null;
      _enter(FireMapPhase.map);
    } else {
      _fillPins();
    }
  }

  void _fillPins() {
    while (_pins.length < FireAlarmTuning.mapPinCount) {
      _addPin();
    }
  }

  void _addPin({int? avoidSpot}) {
    final taken = _pins.map((pin) => pin.spot).toSet();
    final free = [
      for (var i = 0; i < layout.pinSpots.length; i++)
        if (!taken.contains(i)) i,
    ];
    final preferred = free.where((spot) => spot != avoidSpot).toList();
    final pool = preferred.isNotEmpty ? preferred : free;
    final spot = pool[_random.nextInt(pool.length)];
    _pins.add(
      FirePin(
        spot: spot,
        position: layout.pinSpots[spot],
        severity: _rollSeverity(),
        scene: pickFireAlarmScene(spot, _random),
      ),
    );
  }

  FireSeverity _rollSeverity() {
    final roll = _random.nextDouble();
    if (roll < FireAlarmTuning.pinSmallChance) return FireSeverity.small;
    final mediumEdge =
        FireAlarmTuning.pinSmallChance + FireAlarmTuning.pinMediumChance;
    if (roll < mediumEdge) return FireSeverity.medium;
    return FireSeverity.big;
  }
}

Offset _alongRoute(List<Offset> waypoints, double fraction) {
  var total = 0.0;
  for (var i = 1; i < waypoints.length; i++) {
    total += (waypoints[i] - waypoints[i - 1]).distance;
  }
  var remaining = total * fraction;
  for (var i = 1; i < waypoints.length; i++) {
    final length = (waypoints[i] - waypoints[i - 1]).distance;
    if (remaining <= length && length > 0) {
      return Offset.lerp(waypoints[i - 1], waypoints[i], remaining / length)!;
    }
    remaining -= length;
  }
  return waypoints.last;
}
