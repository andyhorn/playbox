// PROTOTYPE, throwaway. Answers the wayfinder ticket "Journey feel: watch vs
// drag-the-truck vs hold-to-go". Lives on the prototype/journey-feel branch
// only and is never merged. See journey_feel_main.dart for how to run it.

import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flame/game.dart';
import 'package:flutter/foundation.dart';
import 'package:playbox/ports/audio_port.dart';

/// How the child moves the truck during the Journey.
enum JourneyVariant {
  /// The truck drives itself. The control.
  watch('A Watch'),

  /// The child drags anywhere and the truck follows the finger's movement.
  drag('B Drag'),

  /// The truck drives while any finger is down.
  holdToGo('C Hold to go');

  const JourneyVariant(this.label);

  /// Short name shown in the parent readout.
  final String label;
}

/// What the truck does when the child stops giving input mid-drive.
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

class _Touch {
  _Touch(this.start, this.startTime) : last = start;

  final Offset start;
  final double startTime;
  Offset last;
  bool moved = false;
  bool dispatched = false;
}

/// Throwaway side-scrolling Journey with three switchable drive controls.
class JourneyFeelGame extends FlameGame {
  /// Creates the prototype game that plays sounds through [audio].
  JourneyFeelGame({required this.audio});

  /// Plays the alarm, siren, honk and arrival sounds.
  final AudioPort audio;

  /// One-line state readout for the parent corner.
  final ValueNotifier<String> readout = ValueNotifier('');

  /// The current drive control.
  JourneyVariant variant = JourneyVariant.watch;

  /// The current behaviour when input stops.
  IdleMode idleMode = IdleMode.waitWithSirens;

  static const double _logicalHeight = 768;
  static const double _truckStartX = 330;
  static const double _arriveX = 5400;
  static const double _siteX = 5800;
  static const double _worldEnd = 6300;
  static const double _groundTop = 540;
  static const double _roadTop = 580;
  static const double _roadBottom = 730;
  static const double _truckHeight = 210;
  static const double _truckWidth = _truckHeight * 640 / 450;
  static const double _truckBottom = 700;
  static const double _driveSpeed = 340;
  static const double _creepSpeed = 70;
  static const double _idleThreshold = 3;
  static const double _nudgeInterval = 4;
  static const double _alarmInterval = 4;
  static const double _arrivedDuration = 5;
  static const double _quietDuration = 4;
  static const double _tapSlop = 12;
  static const double _tapMaxSeconds = 0.35;
  static const Offset _bellCenter = Offset(470, 230);
  static const Offset _needBubbleCenter = Offset(250, 170);

  final Map<int, _Touch> _touches = {};
  Sprite? _truck;
  Sprite? _tree;
  Sprite? _cat;
  final List<Sprite> _clouds = [];

  _Phase _phase = _Phase.alarm;
  double _elapsed = 0;
  double _phaseTime = 0;
  double _truckX = _truckStartX;
  double _truckVelocity = 0;
  double _cameraX = 0;
  double _sinceInput = 0;
  double _nudgeTimer = 0;
  double _alarmTimer = _alarmInterval;
  double _honkBounce = 0;
  double _readoutTimer = 0;

  double _runTime = 0;
  double _longestGap = 0;
  int _touchCount = 0;
  int _honks = 0;
  int _sirens = 0;
  int _runNumber = 0;

  double get _scale => size.y <= 0 ? 1 : size.y / _logicalHeight;
  double get _viewWidth => size.x / _scale;
  bool get _isIdle => _sinceInput > _idleThreshold;

  @override
  Future<void> onLoad() async {
    await super.onLoad();
    _truck = Sprite(await images.load('fire_truck.png'));
    _tree = Sprite(await images.load('dig_site_tree.png'));
    _cat = Sprite(await images.load('tabby_cat.png'));
    for (var i = 1; i <= 4; i++) {
      _clouds.add(Sprite(await images.load('fire_station_cloud_$i.png')));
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
    idleMode = idleMode == IdleMode.waitWithSirens
        ? IdleMode.creep
        : IdleMode.waitWithSirens;
    _publishReadout();
  }

  /// Handles a finger landing at [local] widget coordinates.
  void handlePointerDown(int pointer, Offset local) {
    _touches[pointer] = _Touch(local, _elapsed);
    _sinceInput = 0;
    if (_phase == _Phase.driving) {
      _touchCount++;
    }
    if (_phase == _Phase.alarm && _hitsDispatchTarget(_toWorld(local))) {
      _touches[pointer]!.dispatched = true;
      _dispatch();
    }
  }

  /// Handles a finger moving to [local] widget coordinates.
  void handlePointerMove(int pointer, Offset local) {
    final touch = _touches[pointer];
    if (touch == null) {
      return;
    }
    final delta = local - touch.last;
    touch.last = local;
    if ((local - touch.start).distance > _tapSlop) {
      touch.moved = true;
    }
    _sinceInput = 0;
    final isFirstFinger = _touches.keys.first == pointer;
    if (_phase == _Phase.driving &&
        variant == JourneyVariant.drag &&
        isFirstFinger) {
      _truckX = (_truckX + delta.dx / _scale).clamp(_truckStartX, _arriveX);
    }
  }

  /// Handles a finger lifting at [local] widget coordinates.
  void handlePointerUp(int pointer, Offset local) {
    final touch = _touches.remove(pointer);
    _sinceInput = 0;
    if (touch == null || touch.moved || touch.dispatched) {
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

    final before = _truckX;
    _truckX = (_truckX + _autoVelocity() * dt).clamp(_truckStartX, _arriveX);
    _truckVelocity = dt > 0 ? (_truckX - before) / dt : 0;
    _maybeNudge(dt);

    if (_truckX >= _arriveX) {
      _arrive();
    }
  }

  double _autoVelocity() {
    final idleVelocity = _isIdle && idleMode == IdleMode.creep
        ? _creepSpeed
        : 0.0;
    return switch (variant) {
      JourneyVariant.watch => _driveSpeed,
      JourneyVariant.holdToGo =>
        _touches.isNotEmpty ? _driveSpeed : idleVelocity,
      JourneyVariant.drag => idleVelocity,
    };
  }

  void _maybeNudge(double dt) {
    final nudging =
        variant != JourneyVariant.watch &&
        _isIdle &&
        idleMode == IdleMode.waitWithSirens;
    if (!nudging) {
      _nudgeTimer = _nudgeInterval;
      return;
    }
    _nudgeTimer += dt;
    if (_nudgeTimer >= _nudgeInterval) {
      _nudgeTimer = 0;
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

  void _dispatch() {
    debugPrint('[journey-feel] dispatch variant=${variant.name}');
    _runNumber++;
    _phase = _Phase.driving;
    _phaseTime = 0;
    _runTime = 0;
    _longestGap = 0;
    _sinceInput = 0;
    _touchCount = 1;
    _honks = 0;
    _sirens = 0;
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
  }

  void _resetToAlarm() {
    _phase = _Phase.alarm;
    _phaseTime = 0;
    _truckX = _truckStartX;
    _truckVelocity = 0;
    _alarmTimer = _alarmInterval;
    _touches.clear();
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
    final progress = (_truckX - _truckStartX) / (_arriveX - _truckStartX);
    debugPrint(
      '[journey-feel] run=$_runNumber variant=${variant.name} '
      'idle=${idleMode.name} arrived=${!abandoned} '
      'time=${_runTime.toStringAsFixed(1)}s '
      'longestGap=${_longestGap.toStringAsFixed(1)}s '
      'touches=$_touchCount honks=$_honks sirens=$_sirens '
      'progress=${(progress * 100).round()}%',
    );
  }

  void _publishReadout() {
    final progress = (_truckX - _truckStartX) / (_arriveX - _truckStartX);
    readout.value =
        '${variant.label} · ${idleMode.label} · ${_phase.name} · '
        't ${_runTime.toStringAsFixed(1)}s · gap ${_longestGap.toStringAsFixed(1)}s · '
        'touches $_touchCount · ${(progress * 100).round()}%';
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
    _renderTruck(canvas);
    _renderHints(canvas);
    canvas.restore();
    canvas.restore();
    super.render(canvas);
  }

  void _renderSky(Canvas canvas) {
    final view = Rect.fromLTWH(0, 0, _viewWidth, _logicalHeight);
    canvas.drawRect(view, Paint()..color = const Color(0xFFBFE3F5));
    for (var i = 0; i < 8; i++) {
      final sprite = _clouds.isEmpty ? null : _clouds[i % _clouds.length];
      final x = i * 900.0 + 120 - _cameraX * 0.3;
      final y = 60.0 + (i % 3) * 55;
      sprite?.render(canvas, position: Vector2(x, y), size: Vector2(260, 100));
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
    for (var x = 800.0; x < _arriveX - 200; x += 520) {
      if (x + 400 < _cameraX || x - 400 > _cameraX + _viewWidth) {
        index++;
        continue;
      }
      if (index.isEven) {
        _renderHouse(canvas, x, index);
      } else {
        _tree?.render(
          canvas,
          position: Vector2(x - 130, _groundTop - 270),
          size: Vector2(260, 280),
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
    _tree?.render(
      canvas,
      position: Vector2(_needBubbleCenter.dx - 70, _needBubbleCenter.dy - 80),
      size: Vector2(140, 151),
    );
    _cat?.render(
      canvas,
      position: Vector2(_needBubbleCenter.dx - 20, _needBubbleCenter.dy - 70),
      size: Vector2(64, 70),
    );
  }

  void _renderRescueSite(Canvas canvas) {
    _tree?.render(
      canvas,
      position: Vector2(_siteX - 230, _groundTop - 490),
      size: Vector2(460, 496),
    );
    final arrived = _phase == _Phase.arrived;
    final hop = arrived ? (math.sin(_phaseTime * 10).abs() * 40) : 0.0;
    final catTop = arrived ? _groundTop - 160 - hop : _groundTop - 400;
    final catX = arrived ? _arriveX + 200 : _siteX - 40;
    _cat?.render(
      canvas,
      position: Vector2(catX, catTop),
      size: Vector2(120, 130),
    );
    if (arrived) {
      _renderConfetti(canvas);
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
    _truck?.render(
      canvas,
      position: Vector2(rect.left, rect.top),
      size: Vector2(rect.width, rect.height),
    );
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
    final showHint =
        _phase == _Phase.driving && variant != JourneyVariant.watch && _isIdle;
    if (!showHint) {
      return;
    }
    if (variant == JourneyVariant.drag) {
      final start = Offset(truck.right + 30 + pulse * 40, truck.center.dy);
      final arrow = Path()
        ..moveTo(start.dx, start.dy - 45)
        ..lineTo(start.dx + 70, start.dy)
        ..lineTo(start.dx, start.dy + 45)
        ..close();
      canvas.drawPath(arrow, Paint()..color = const Color(0xDDFFFFFF));
    } else {
      canvas.drawCircle(
        Offset(truck.center.dx, truck.bottom + 10),
        40 + pulse * 25,
        hintPaint,
      );
    }
  }
}
