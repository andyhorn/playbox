// PROTOTYPE, throwaway, for the wayfinder ticket "Journey feel" (round 2:
// A Watch, C Hold to go, D Tap to rev, with road stops). Lives on the
// prototype/journey-feel branch only and is never merged. See
// journey_feel_main.dart for how to run it.
//
// Round 2: Drag was dropped, Tap to rev was added, and the road gained three
// stops (a car, a red light, a dog) that hold the truck until the child acts.

import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flame/game.dart';
import 'package:flutter/foundation.dart';
import 'package:playbox/ports/audio_port.dart';

/// How the child moves the truck between road stops.
enum JourneyVariant {
  /// The truck drives itself. The control.
  watch('A Watch'),

  /// The truck drives while any finger is down.
  holdToGo('C Hold to go'),

  /// Each tap gives the truck a burst of speed.
  tapToRev('D Tap to rev');

  const JourneyVariant(this.label);

  /// Short name shown in the parent readout.
  final String label;
}

/// What the truck does when the child stops giving input between stops.
enum IdleMode {
  /// The truck stops and nudges with lights and the siren.
  waitWithSirens('idle: wait + sirens'),

  /// The truck keeps rolling slowly on its own.
  creep('idle: creep');

  const IdleMode(this.label);

  /// Short name shown in the parent readout.
  final String label;
}

enum _Phase { alarm, driving, arrived, quiet }

enum _StopKind { car, light, dog }

class _RoadStop {
  _RoadStop(this.kind, this.x);

  final _StopKind kind;
  final double x;
  bool cleared = false;
  double clearedFor = 0;
  double blockedFor = 0;
  double nudgeTimer = JourneyFeelGame._nudgeInterval;

  double get truckStopX => x - 330;

  void reset() {
    cleared = false;
    clearedFor = 0;
    blockedFor = 0;
    nudgeTimer = JourneyFeelGame._nudgeInterval;
  }
}

class _Touch {
  _Touch(this.start, this.startTime);

  final Offset start;
  final double startTime;
  bool moved = false;
  bool consumed = false;
}

/// Throwaway side-scrolling Journey with road stops and three drive controls.
class JourneyFeelGame extends FlameGame {
  /// Creates the prototype game that plays sounds through [audio].
  JourneyFeelGame({required this.audio});

  /// Plays the alarm, siren, honk, stop and arrival sounds.
  final AudioPort audio;

  /// One-line state readout for the parent corner.
  final ValueNotifier<String> readout = ValueNotifier('');

  /// The current drive control.
  JourneyVariant variant = JourneyVariant.watch;

  /// The current behaviour when input stops between road stops.
  IdleMode idleMode = IdleMode.waitWithSirens;

  static const double _logicalHeight = 768;
  static const double _truckStartX = 330;
  static const double _arriveX = 3300;
  static const double _siteX = 3700;
  static const double _worldEnd = 4200;
  static const double _groundTop = 540;
  static const double _roadTop = 580;
  static const double _roadBottom = 730;
  static const double _truckHeight = 210;
  static const double _truckWidth = _truckHeight * 640 / 450;
  static const double _truckBottom = 700;
  static const double _driveSpeed = 420;
  static const double _creepSpeed = 70;
  static const double _revImpulse = 300;
  static const double _revMaxSpeed = 650;
  static const double _revDecay = 450;
  static const double _idleThreshold = 3;
  static const double _stopNudgeAfter = 5;
  static const double _nudgeInterval = 4;
  static const double _alarmInterval = 4;
  static const double _clearAnimation = 1;
  static const double _arrivedDuration = 5;
  static const double _quietDuration = 4;
  static const double _tapSlop = 12;
  static const double _tapMaxSeconds = 0.35;
  static const Offset _bellCenter = Offset(470, 230);
  static const Offset _needBubbleCenter = Offset(250, 170);

  final List<_RoadStop> _stops = [
    _RoadStop(_StopKind.car, 1400),
    _RoadStop(_StopKind.light, 2150),
    _RoadStop(_StopKind.dog, 2900),
  ];

  final Map<int, _Touch> _touches = {};
  final Map<String, Sprite> _sprites = {};

  _Phase _phase = _Phase.alarm;
  double _elapsed = 0;
  double _phaseTime = 0;
  double _truckX = _truckStartX;
  double _truckVelocity = 0;
  double _revVelocity = 0;
  double _cameraX = 0;
  double _sinceInput = 0;
  double _idleNudgeTimer = 0;
  double _alarmTimer = _alarmInterval;
  double _honkBounce = 0;
  double _readoutTimer = 0;

  double _runTime = 0;
  double _longestGap = 0;
  int _touchCount = 0;
  int _honks = 0;
  int _sirens = 0;
  int _runNumber = 0;
  final List<String> _stopWaits = [];

  double get _scale => size.y <= 0 ? 1 : size.y / _logicalHeight;
  double get _viewWidth => size.x / _scale;
  bool get _isIdle => _sinceInput > _idleThreshold;
  double get _progress => (_truckX - _truckStartX) / (_arriveX - _truckStartX);

  _RoadStop? get _blockingStop {
    for (final stop in _stops) {
      if (!stop.cleared) {
        return stop;
      }
    }
    return null;
  }

  bool get _isBlocked {
    final stop = _blockingStop;
    return stop != null && _truckX >= stop.truckStopX - 0.5;
  }

  @override
  Future<void> onLoad() async {
    await super.onLoad();
    const files = [
      'fire_truck.png',
      'dig_site_tree.png',
      'tabby_cat.png',
      'move_obstacle_car.png',
      'move_obstacle_traffic_light.png',
      'move_obstacle_pet.png',
      'fire_station_cloud_1.png',
      'fire_station_cloud_2.png',
      'fire_station_cloud_3.png',
      'fire_station_cloud_4.png',
    ];
    for (final file in files) {
      _sprites[file] = Sprite(await images.load(file));
    }
  }

  /// Switches to the next drive control and restarts at the station.
  void cycleVariant() {
    _abandonRunIfDriving();
    variant = JourneyVariant
        .values[(variant.index + 1) % JourneyVariant.values.length];
    _resetToAlarm();
  }

  /// Switches between waiting and creeping when input stops.
  void toggleIdleMode() {
    _abandonRunIfDriving();
    idleMode = idleMode == IdleMode.waitWithSirens
        ? IdleMode.creep
        : IdleMode.waitWithSirens;
    _resetToAlarm();
  }

  /// Handles a finger landing at [local] widget coordinates.
  void handlePointerDown(int pointer, Offset local) {
    final touch = _Touch(local, _elapsed);
    _touches[pointer] = touch;
    _sinceInput = 0;
    final world = _toWorld(local);
    if (_phase == _Phase.alarm) {
      if (_hitsDispatchTarget(world)) {
        touch.consumed = true;
        _dispatch();
      }
      return;
    }
    if (_phase != _Phase.driving) {
      return;
    }
    _touchCount++;
    if (_tryClearStop(world)) {
      _touches.remove(pointer);
      return;
    }
    if (variant == JourneyVariant.tapToRev) {
      _revVelocity = math.min(_revMaxSpeed, _revVelocity + _revImpulse);
    }
  }

  /// Handles a finger moving to [local] widget coordinates.
  void handlePointerMove(int pointer, Offset local) {
    final touch = _touches[pointer];
    if (touch == null) {
      return;
    }
    if ((local - touch.start).distance > _tapSlop) {
      touch.moved = true;
    }
    _sinceInput = 0;
  }

  /// Handles a finger lifting at [local] widget coordinates.
  void handlePointerUp(int pointer, Offset local) {
    final touch = _touches.remove(pointer);
    _sinceInput = 0;
    if (touch == null || touch.moved || touch.consumed) {
      return;
    }
    final quick = _elapsed - touch.startTime <= _tapMaxSeconds;
    if (quick && _phase == _Phase.driving) {
      _handleTruckTap(_toWorld(local));
    }
  }

  /// Handles the system cancelling a finger.
  void handlePointerCancel(int pointer) => _touches.remove(pointer);

  @override
  void update(double dt) {
    super.update(dt);
    _elapsed += dt;
    _phaseTime += dt;
    _honkBounce = math.max(0, _honkBounce - dt * 3);
    for (final stop in _stops.where((s) => s.cleared)) {
      stop.clearedFor += dt;
    }
    switch (_phase) {
      case _Phase.alarm:
        _updateAlarm(dt);
      case _Phase.driving:
        _updateDriving(dt);
      case _Phase.arrived:
        if (_phaseTime >= _arrivedDuration) {
          _enterQuiet();
        }
      case _Phase.quiet:
        if (_phaseTime >= _quietDuration) {
          _resetToAlarm();
        }
    }
    _updateCamera(dt);
    _readoutTimer -= dt;
    if (_readoutTimer <= 0) {
      _readoutTimer = 0.2;
      _publishReadout();
    }
  }

  void _updateAlarm(double dt) {
    if (const bool.fromEnvironment('JOURNEY_AUTO_DISPATCH') &&
        _phaseTime > 1) {
      _dispatch();
      return;
    }
    _alarmTimer += dt;
    if (_alarmTimer >= _alarmInterval) {
      _alarmTimer = 0;
      audio.play(
        SoundCue.fireStationEntry,
        intensity: SoundIntensity.loudAlert,
      );
    }
  }

  void _updateDriving(double dt) {
    _runTime += dt;
    if (_touches.isNotEmpty) {
      _sinceInput = 0;
    } else {
      _sinceInput += dt;
    }
    _longestGap = math.max(_longestGap, _sinceInput);
    _revVelocity = math.max(0, _revVelocity - _revDecay * dt);

    if (_isBlocked) {
      _updateBlocked(dt);
      return;
    }

    final limit = _blockingStop?.truckStopX ?? _arriveX;
    final before = _truckX;
    _truckX = math.min(limit, _truckX + _desiredVelocity() * dt);
    _truckVelocity = dt > 0 ? (_truckX - before) / dt : 0;
    _maybeIdleNudge(dt);

    if (_truckX >= _arriveX) {
      _arrive();
    }
  }

  void _updateBlocked(double dt) {
    final stop = _blockingStop!;
    _truckVelocity = 0;
    _revVelocity = 0;
    _idleNudgeTimer = _nudgeInterval;
    stop.blockedFor += dt;
    if (stop.blockedFor < _stopNudgeAfter) {
      return;
    }
    stop.nudgeTimer += dt;
    if (stop.nudgeTimer >= _nudgeInterval) {
      stop.nudgeTimer = 0;
      audio.play(SoundCue.shapeHintPop);
    }
  }

  double _desiredVelocity() {
    final idleVelocity = _isIdle && idleMode == IdleMode.creep
        ? _creepSpeed
        : 0.0;
    return switch (variant) {
      JourneyVariant.watch => _driveSpeed,
      JourneyVariant.holdToGo =>
        _touches.isNotEmpty ? _driveSpeed : idleVelocity,
      JourneyVariant.tapToRev => math.max(_revVelocity, idleVelocity),
    };
  }

  void _maybeIdleNudge(double dt) {
    final nudging =
        variant != JourneyVariant.watch &&
        _isIdle &&
        idleMode == IdleMode.waitWithSirens;
    if (!nudging) {
      _idleNudgeTimer = _nudgeInterval;
      return;
    }
    _idleNudgeTimer += dt;
    if (_idleNudgeTimer >= _nudgeInterval) {
      _idleNudgeTimer = 0;
      audio.play(SoundCue.fireTruckSiren, intensity: SoundIntensity.loudAlert);
    }
  }

  void _updateCamera(double dt) {
    final maxCamera = math.max(0.0, _worldEnd - _viewWidth);
    final target = (_truckX - _viewWidth / 3).clamp(0.0, maxCamera);
    if (_phase == _Phase.quiet) {
      _cameraX = target;
      return;
    }
    _cameraX += (target - _cameraX) * math.min(1, dt * 5);
  }

  bool _tryClearStop(Offset world) {
    final stop = _blockingStop;
    final onScreen = stop != null && stop.x - _cameraX < _viewWidth + 100;
    if (stop == null || !onScreen) {
      return false;
    }
    final onObstacle = _obstacleRect(stop).inflate(60).contains(world);
    final honkClears =
        _isBlocked &&
        stop.kind != _StopKind.light &&
        _truckRect().inflate(30).contains(world);
    if (!onObstacle && !honkClears) {
      return false;
    }
    if (honkClears && !onObstacle) {
      _honks++;
      _honkBounce = 1;
      audio.play(SoundCue.trafficConeBeep);
    }
    _clearStop(stop);
    return true;
  }

  void _clearStop(_RoadStop stop) {
    final wait = _isBlocked ? '${stop.blockedFor.toStringAsFixed(1)}s' : 'early';
    stop.cleared = true;
    _stopWaits.add('${stop.kind.name}=$wait');
    _sinceInput = 0;
    audio.play(switch (stop.kind) {
      _StopKind.car => SoundCue.trafficConeBeep,
      _StopKind.light => SoundCue.activityCorrectChime,
      _StopKind.dog => SoundCue.shapeSnapChime,
    });
  }

  void _dispatch() {
    _runNumber++;
    debugPrint('[journey-feel] dispatch variant=${variant.name}');
    _phase = _Phase.driving;
    _phaseTime = 0;
    _runTime = 0;
    _longestGap = 0;
    _sinceInput = 0;
    _touchCount = 1;
    _honks = 0;
    _sirens = 0;
    _stopWaits.clear();
    audio.play(SoundCue.fireTruckSiren, intensity: SoundIntensity.loudAlert);
  }

  void _arrive() {
    _logRun(abandoned: false);
    _phase = _Phase.arrived;
    _phaseTime = 0;
    _truckVelocity = 0;
    audio.play(SoundCue.catMeow);
    audio.play(SoundCue.celebrationFanfare);
  }

  void _enterQuiet() {
    _phase = _Phase.quiet;
    _phaseTime = 0;
    _truckX = _truckStartX;
    for (final stop in _stops) {
      stop.reset();
    }
  }

  void _resetToAlarm() {
    _runTime = 0;
    _longestGap = 0;
    _touchCount = 0;
    _phase = _Phase.alarm;
    _phaseTime = 0;
    _truckX = _truckStartX;
    _truckVelocity = 0;
    _revVelocity = 0;
    _alarmTimer = _alarmInterval;
    _touches.clear();
    for (final stop in _stops) {
      stop.reset();
    }
    _publishReadout();
  }

  void _abandonRunIfDriving() {
    if (_phase == _Phase.driving) {
      _logRun(abandoned: true);
    }
  }

  void _handleTruckTap(Offset world) {
    final truck = _truckRect();
    if (!truck.inflate(30).contains(world)) {
      return;
    }
    if (world.dy < truck.top + truck.height / 3) {
      _sirens++;
      audio.play(SoundCue.fireTruckSiren, intensity: SoundIntensity.loudAlert);
    } else {
      _honks++;
      _honkBounce = 1;
      // No honk recording exists yet; the cone beep stands in.
      audio.play(SoundCue.trafficConeBeep);
    }
  }

  void _logRun({required bool abandoned}) {
    debugPrint(
      '[journey-feel] run=$_runNumber variant=${variant.name} '
      'idle=${idleMode.name} arrived=${!abandoned} '
      'time=${_runTime.toStringAsFixed(1)}s '
      'stops=[${_stopWaits.join(', ')}] '
      'longestGap=${_longestGap.toStringAsFixed(1)}s '
      'touches=$_touchCount honks=$_honks sirens=$_sirens '
      'progress=${(_progress * 100).round()}%',
    );
  }

  void _publishReadout() {
    final where = _isBlocked
        ? 'stop: ${_blockingStop!.kind.name}'
        : _phase.name;
    final time = _runTime.toStringAsFixed(1);
    final gap = _longestGap.toStringAsFixed(1);
    final progress = (_progress * 100).round();
    readout.value =
        '${variant.label} · ${idleMode.label} · $where · '
        't ${time}s · gap ${gap}s · touches $_touchCount · $progress%';
  }

  Offset _toWorld(Offset local) =>
      Offset(local.dx / _scale + _cameraX, local.dy / _scale);

  bool _hitsDispatchTarget(Offset world) {
    final onTruck = _truckRect().inflate(40).contains(world);
    final onBell = (world - _bellCenter).distance <= 90;
    final onBubble = (world - _needBubbleCenter).distance <= 110;
    return onTruck || onBell || onBubble;
  }

  Rect _truckRect() => Rect.fromLTWH(
    _truckX - _truckWidth / 2,
    _truckBottom - _truckHeight,
    _truckWidth,
    _truckHeight,
  );

  Rect _obstacleRect(_RoadStop stop) => switch (stop.kind) {
    _StopKind.car => Rect.fromLTWH(stop.x - 140, _truckBottom - 164, 280, 164),
    _StopKind.light => Rect.fromLTWH(stop.x - 64, _groundTop - 330, 127, 300),
    _StopKind.dog => Rect.fromLTWH(stop.x - 85, _truckBottom - 176, 170, 176),
  };

  @override
  void render(Canvas canvas) {
    canvas.save();
    canvas.scale(_scale);
    _renderSky(canvas);
    canvas.save();
    canvas.translate(-_cameraX, 0);
    _renderGround(canvas);
    _renderScenery(canvas);
    _renderStation(canvas);
    _renderRescueSite(canvas);
    for (final stop in _stops) {
      _renderStop(canvas, stop);
    }
    _renderTruck(canvas);
    _renderHints(canvas);
    canvas.restore();
    canvas.restore();
    super.render(canvas);
  }

  void _drawSprite(
    Canvas canvas,
    String file,
    Rect rect, {
    double opacity = 1,
  }) {
    final sprite = _sprites[file];
    if (sprite == null) {
      return;
    }
    sprite.render(
      canvas,
      position: Vector2(rect.left, rect.top),
      size: Vector2(rect.width, rect.height),
      overridePaint: Paint()
        ..color = Color.fromRGBO(255, 255, 255, opacity.clamp(0, 1)),
    );
  }

  void _renderSky(Canvas canvas) {
    final view = Rect.fromLTWH(0, 0, _viewWidth, _logicalHeight);
    canvas.drawRect(view, Paint()..color = const Color(0xFFBFE3F5));
    for (var i = 0; i < 8; i++) {
      final x = i * 900.0 + 120 - _cameraX * 0.3;
      final y = 60.0 + (i % 3) * 55;
      _drawSprite(
        canvas,
        'fire_station_cloud_${i % 4 + 1}.png',
        Rect.fromLTWH(x, y, 260, 100),
      );
    }
    final hills = Paint()..color = const Color(0xFF9BCB8A);
    for (var i = 0; i < 14; i++) {
      final x = i * 620.0 - _cameraX * 0.5;
      canvas.drawOval(Rect.fromLTWH(x, 430, 760, 260), hills);
    }
  }

  void _renderGround(Canvas canvas) {
    canvas.drawRect(
      Rect.fromLTWH(-200, _groundTop, _worldEnd + 400, _logicalHeight),
      Paint()..color = const Color(0xFF7DBB63),
    );
    canvas.drawRect(
      Rect.fromLTRB(-200, _roadTop, _worldEnd + 200, _roadBottom),
      Paint()..color = const Color(0xFF8A8F96),
    );
    final dash = Paint()..color = const Color(0xFFF4E3A1);
    final midY = (_roadTop + _roadBottom) / 2;
    for (var x = 0.0; x < _worldEnd; x += 140) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(x, midY - 5, 70, 10),
          const Radius.circular(5),
        ),
        dash,
      );
    }
  }

  void _renderScenery(Canvas canvas) {
    var index = 0;
    for (var x = 850.0; x < _arriveX - 200; x += 520) {
      if (index.isEven) {
        _renderHouse(canvas, x, index);
      } else {
        _drawSprite(
          canvas,
          'dig_site_tree.png',
          Rect.fromLTWH(x - 130, _groundTop - 270, 260, 280),
        );
      }
      index++;
    }
  }

  void _renderHouse(Canvas canvas, double x, int index) {
    const wallColors = [
      Color(0xFFF2C14E),
      Color(0xFF8FC1E3),
      Color(0xFFE8A0BF),
      Color(0xFFB5D99C),
    ];
    final wall = Rect.fromLTWH(x - 120, _groundTop - 190, 240, 200);
    canvas.drawRect(
      wall,
      Paint()..color = wallColors[(index ~/ 2) % wallColors.length],
    );
    final roof = Path()
      ..moveTo(wall.left - 25, wall.top)
      ..lineTo(wall.center.dx, wall.top - 110)
      ..lineTo(wall.right + 25, wall.top)
      ..close();
    canvas.drawPath(roof, Paint()..color = const Color(0xFFB5523B));
    final window = Paint()..color = const Color(0xFFE6F4FA);
    canvas.drawRect(
      Rect.fromLTWH(wall.left + 30, wall.top + 40, 60, 55),
      window,
    );
    canvas.drawRect(
      Rect.fromLTWH(wall.right - 90, wall.top + 40, 60, 55),
      window,
    );
    canvas.drawRect(
      Rect.fromLTWH(wall.center.dx - 30, wall.bottom - 95, 60, 95),
      Paint()..color = const Color(0xFF7A4E2D),
    );
  }

  void _renderStation(Canvas canvas) {
    final building = Rect.fromLTWH(60, 250, 560, _groundTop - 250 + 10);
    canvas.drawRect(building, Paint()..color = const Color(0xFFC8462F));
    canvas.drawRect(
      Rect.fromLTWH(
        building.left - 20,
        building.top - 40,
        building.width + 40,
        50,
      ),
      Paint()..color = const Color(0xFF8E2F21),
    );
    canvas.drawRect(
      Rect.fromLTWH(140, 330, 380, building.bottom - 330),
      Paint()..color = const Color(0xFF5B5F66),
    );
    final ringing = _phase == _Phase.alarm;
    final shake = ringing ? math.sin(_elapsed * 30) * 8 : 0.0;
    final pulse = ringing ? 1 + 0.12 * math.sin(_elapsed * 8) : 1.0;
    canvas.drawCircle(
      _bellCenter.translate(shake, 0),
      48 * pulse,
      Paint()..color = const Color(0xFFF2B632),
    );
    canvas.drawCircle(
      _bellCenter.translate(shake, 36),
      12,
      Paint()..color = const Color(0xFF8E5B12),
    );
    if (ringing) {
      _renderNeedBubble(canvas, pulse);
    }
  }

  void _renderNeedBubble(Canvas canvas, double pulse) {
    final bubble = Paint()..color = const Color(0xFFFFFFFF);
    canvas.drawCircle(_needBubbleCenter, 105 * pulse, bubble);
    final tail = Path()
      ..moveTo(_needBubbleCenter.dx + 40, _needBubbleCenter.dy + 85)
      ..lineTo(_needBubbleCenter.dx + 110, _needBubbleCenter.dy + 150)
      ..lineTo(_needBubbleCenter.dx + 80, _needBubbleCenter.dy + 70)
      ..close();
    canvas.drawPath(tail, bubble);
    _drawSprite(
      canvas,
      'dig_site_tree.png',
      Rect.fromLTWH(
        _needBubbleCenter.dx - 70,
        _needBubbleCenter.dy - 80,
        140,
        151,
      ),
    );
    _drawSprite(
      canvas,
      'tabby_cat.png',
      Rect.fromLTWH(
        _needBubbleCenter.dx - 20,
        _needBubbleCenter.dy - 70,
        64,
        70,
      ),
    );
  }

  void _renderRescueSite(Canvas canvas) {
    _drawSprite(
      canvas,
      'dig_site_tree.png',
      Rect.fromLTWH(_siteX - 230, _groundTop - 490, 460, 496),
    );
    final arrived = _phase == _Phase.arrived;
    final hop = arrived ? (math.sin(_phaseTime * 10).abs() * 40) : 0.0;
    final catTop = arrived ? _groundTop - 160 - hop : _groundTop - 400;
    final catX = arrived ? _arriveX + 200 : _siteX - 40;
    _drawSprite(canvas, 'tabby_cat.png', Rect.fromLTWH(catX, catTop, 120, 130));
    if (arrived) {
      _renderConfetti(canvas);
    }
  }

  void _renderStop(Canvas canvas, _RoadStop stop) {
    final rect = _obstacleRect(stop);
    final t = stop.clearedFor;
    switch (stop.kind) {
      case _StopKind.car:
        final drive = stop.cleared ? t * t * 900 : 0.0;
        final fade = stop.cleared ? 1 - t / _clearAnimation : 1.0;
        _drawSprite(
          canvas,
          'move_obstacle_car.png',
          rect.translate(drive, 0),
          opacity: fade,
        );
      case _StopKind.light:
        _drawSprite(canvas, 'move_obstacle_traffic_light.png', rect);
        _renderLightState(canvas, rect, green: stop.cleared);
      case _StopKind.dog:
        final p = stop.cleared ? (t / _clearAnimation).clamp(0.0, 1.0) : 0.0;
        final hop = math.sin(p * math.pi) * 90;
        final fade = 1 - p;
        _drawSprite(
          canvas,
          'move_obstacle_pet.png',
          rect.translate(p * 60, p * 120 - hop),
          opacity: fade,
        );
    }
  }

  void _renderLightState(Canvas canvas, Rect rect, {required bool green}) {
    final unit = rect.width / 127;
    final off = Paint()..color = const Color(0xCC2A2A2A);
    final lamps = [57.0, 127.0, 190.0];
    final lit = green ? 2 : 0;
    for (var i = 0; i < lamps.length; i++) {
      if (i == lit) {
        continue;
      }
      canvas.drawCircle(
        Offset(rect.left + 63 * unit, rect.top + lamps[i] * unit),
        27 * unit,
        off,
      );
    }
  }

  void _renderConfetti(Canvas canvas) {
    const colors = [
      Color(0xFFF2B632),
      Color(0xFFE8505B),
      Color(0xFF4FB0E3),
      Color(0xFF7DC95E),
    ];
    for (var i = 0; i < 30; i++) {
      final x = _arriveX - 300 + (i * 53) % 900;
      final y = (i * 97 + _phaseTime * 260) % 600;
      canvas.drawCircle(
        Offset(x.toDouble(), y),
        9,
        Paint()..color = colors[i % colors.length],
      );
    }
  }

  void _renderTruck(Canvas canvas) {
    final moving = _truckVelocity.abs() > 5;
    final bob = moving ? math.sin(_elapsed * 22) * 3 : 0.0;
    final bounce = _honkBounce * 18;
    final rect = _truckRect().translate(0, bob - bounce);
    _drawSprite(canvas, 'fire_truck.png', rect);
    final lightsOn = _phase == _Phase.driving || _phase == _Phase.alarm;
    if (lightsOn) {
      final flash = (_elapsed * 6).floor().isEven;
      final beacon = Offset(
        rect.left + rect.width * 0.735,
        rect.top + rect.height * 0.13,
      );
      canvas.drawCircle(
        beacon,
        26,
        Paint()
          ..color = flash ? const Color(0xAAFF3B30) : const Color(0xAA3B82FF)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10),
      );
    }
  }

  void _renderHints(Canvas canvas) {
    final pulse = 0.5 + 0.5 * math.sin(_elapsed * 6);
    final hintPaint = Paint()
      ..color = Color.fromARGB((120 + 100 * pulse).round(), 255, 255, 255)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 10;
    final truck = _truckRect();
    if (_phase == _Phase.alarm) {
      canvas.drawCircle(
        truck.center,
        truck.width * 0.6 + pulse * 20,
        hintPaint,
      );
      return;
    }
    if (_phase != _Phase.driving) {
      return;
    }
    final stop = _blockingStop;
    if (_isBlocked && stop != null && stop.blockedFor >= _stopNudgeAfter) {
      final obstacle = _obstacleRect(stop);
      canvas.drawCircle(
        obstacle.center,
        obstacle.longestSide * 0.6 + pulse * 25,
        hintPaint,
      );
      return;
    }
    final idleHint = !_isBlocked && variant != JourneyVariant.watch && _isIdle;
    if (idleHint) {
      canvas.drawCircle(
        Offset(truck.center.dx, truck.bottom + 10),
        40 + pulse * 25,
        hintPaint,
      );
    }
  }
}
