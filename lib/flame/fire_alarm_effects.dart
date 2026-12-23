import 'dart:ui';

import 'package:flame/components.dart';
import 'package:playbox/controllers/fire_alarm_controller.dart';
import 'package:playbox/flame/water_stream_arc.dart';
import 'package:playbox/flame/world_stage_primitives.dart' as stage;

const List<Color> _confettiColors = [
  Color(0xFFFFD54F),
  Color(0xFFE57373),
  Color(0xFF64B5F6),
  Color(0xFF81C784),
];

/// Turns [FireAlarmEffectEvent]s into particles and arcs on the stage.
class FireAlarmEffectPlayer {
  /// Creates a player that adds particles to [stageRoot], draws streams on
  /// [waterArc] and bounces the Fire Truck through [bounceTruck].
  FireAlarmEffectPlayer({
    required this.stageRoot,
    required this.waterArc,
    required this.bounceTruck,
  });

  /// Where particles are added.
  final Component stageRoot;

  /// Draws the stream from the nozzle.
  final WaterStreamArcComponent waterArc;

  /// Bounces the Fire Truck.
  final void Function() bounceTruck;

  /// Shows [event].
  void play(FireAlarmEffectEvent event) {
    switch (event.type) {
      case FireAlarmEffectType.waterStream:
        _waterStream(event);
      case FireAlarmEffectType.waterSplash:
        _burst(event.position, const Color(0xFF81D4FA), 12, 0.55);
      case FireAlarmEffectType.fireHit:
        _burst(event.position, const Color(0xFFB3E5FC), 8, 0.5);
      case FireAlarmEffectType.fireExtinguished:
        _fireExtinguished(event);
      case FireAlarmEffectType.fireTruckBounce:
        bounceTruck();
        _burst(
          event.position.translate(70, -56),
          const Color(0xFFFFEB3B),
          event.subdued ? 4 : 8,
          0.45,
        );
      case FireAlarmEffectType.alarmCelebration:
        _alarmCelebration(event);
      case FireAlarmEffectType.sleepyZzz:
        stage.addCappedParticle(
          stageRoot,
          stage.createSleepyZzzParticles(origin: event.position),
        );
    }
  }

  void _burst(
    Offset origin,
    Color color,
    int count,
    double lifespan, {
    bool uncapped = false,
  }) {
    final effect = stage.createBurstParticles(
      origin: origin,
      color: color,
      count: count,
      lifespan: lifespan,
    );
    if (uncapped) {
      stageRoot.add(effect);
    } else {
      stage.addCappedParticle(stageRoot, effect);
    }
  }

  void _waterStream(FireAlarmEffectEvent event) {
    final target = event.targetPosition ?? event.position;
    waterArc.showStream(target);
  }

  void _fireExtinguished(FireAlarmEffectEvent event) {
    final scale = event.big ? 2 : 1;
    final yellow = event.subdued ? 5 : 12 * scale;
    _burst(event.position, const Color(0xFFECEFF1), 14 * scale, 0.65);
    _burst(event.position, const Color(0xFFFFF176), yellow, 0.6);
    if (event.big) {
      stageRoot.add(
        stage.createFloatingStarParticles(
          origin: event.position,
          count: event.subdued ? 2 : 5,
        ),
      );
    }
  }

  void _alarmCelebration(FireAlarmEffectEvent event) {
    switch (event.variant % 3) {
      case 0:
        _sparkleSendOff(event);
      case 1:
        _starShowerSendOff(event);
      default:
        _confettiSendOff(event);
    }
  }

  void _sparkleSendOff(FireAlarmEffectEvent event) {
    const sparkles = [Color(0xFFFFF176), Color(0xFFFFFFFF), Color(0xFFFFD54F)];
    final count = event.subdued ? 6 : 14;
    final origin = event.position.translate(0, -40);
    for (final color in sparkles) {
      _burst(origin, color, count, 0.9, uncapped: true);
    }
    stageRoot.add(
      stage.createFloatingStarParticles(
        origin: event.position.translate(0, -120),
        count: event.subdued ? 3 : 7,
      ),
    );
  }

  void _starShowerSendOff(FireAlarmEffectEvent event) {
    const starCount = 7;
    final spacing = stage.worldStageVirtualWidth / (starCount + 1);
    for (var i = 1; i <= starCount; i++) {
      final origin = Offset(spacing * i, i.isEven ? 420 : 520);
      stageRoot.add(
        stage.createFloatingStarParticles(
          origin: origin,
          count: event.subdued ? 2 : 5,
        ),
      );
    }
  }

  void _confettiSendOff(FireAlarmEffectEvent event) {
    final count = event.subdued ? 4 : 10;
    for (final x in const [300.0, 683.0, 1066.0]) {
      _burstConfetti(Offset(x, 520), count);
    }
    _burstConfetti(event.position.translate(0, -40), count);
  }

  void _burstConfetti(Offset origin, int count) {
    for (final color in _confettiColors) {
      _burst(origin, color, count, 0.9, uncapped: true);
    }
  }
}
