import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:playbox/controllers/fire_station_controller.dart';
import 'package:playbox/controllers/fire_station_town.dart';
import 'package:playbox/controllers/parent_settings_controller.dart';
import 'package:playbox/flame/fire_station_backdrop.dart';
import 'package:playbox/flame/world_stage_primitives.dart'
    show cloudDriftPixels;
import 'package:playbox/ports/audio_port.dart';
import 'package:playbox/ports/clock.dart';
import 'package:playbox/ports/settings_store.dart';

import '../helpers/fire_station_points.dart';

class _SilentAudioPort implements AudioPort {
  @override
  void play(
    SoundCue cue, {
    SoundIntensity intensity = SoundIntensity.standard,
    double volume = 1.0,
  }) {}
}

class _FakeClock implements Clock {
  _FakeClock(this._now);

  DateTime _now;

  void advance(Duration delta) {
    _now = _now.add(delta);
  }

  @override
  DateTime now() => _now;
}

const double _minTarget = 120;
const double _rounding = 1e-6;
const double _minGap = 24;
const double _chromeClearance = 140;
const Rect _homeButton = Rect.fromLTRB(16, 16, 128, 128);
const Rect _parentGate = Rect.fromLTRB(1274, 16, 1350, 92);

double _gapBetween(Rect a, Rect b) {
  final dx = math.max(0.0, math.max(a.left - b.right, b.left - a.right));
  final dy = math.max(0.0, math.max(a.top - b.bottom, b.top - a.bottom));
  return math.sqrt(dx * dx + dy * dy);
}

typedef _Target = ({String name, Rect rect});

void main() {
  late FireStationController controller;
  late _FakeClock clock;

  setUp(() {
    clock = _FakeClock(DateTime(2026, 12, 7, 10, 0));
    final parentSettings = ParentSettingsController(
      settings: InMemorySettingsStore(),
      clock: clock,
    );
    controller = FireStationController(
      audio: _SilentAudioPort(),
      clock: clock,
      parentSettings: parentSettings,
      random: math.Random(3),
    );
    addTearDown(() {
      controller.dispose();
      parentSettings.dispose();
    });
  });

  List<_Target> interactiveTargets() {
    return [
      (name: 'Fire Truck', rect: controller.truckHitRect),
      for (var i = 0; i < controller.fireSlots.length; i++)
        (name: 'fire slot $i', rect: controller.fireSlotRect(i)),
      for (final (i, hotspot) in controller.townHotspots.indexed)
        (name: '${hotspot.kind.name} $i', rect: hotspot.hitRect),
    ];
  }

  void expectLayoutHolds(String moment) {
    final targets = interactiveTargets();
    for (final target in targets) {
      expect(
        target.rect.width >= _minTarget - _rounding &&
            target.rect.height >= _minTarget - _rounding,
        isTrue,
        reason: '${target.name} ${target.rect.size} is under 120x120 $moment',
      );
      expect(
        _gapBetween(target.rect, _homeButton),
        greaterThanOrEqualTo(_chromeClearance),
        reason: '${target.name} is within 140 px of Home $moment',
      );
      expect(
        _gapBetween(target.rect, _parentGate),
        greaterThanOrEqualTo(_chromeClearance),
        reason: '${target.name} is within 140 px of the Parent Gate $moment',
      );
    }
    for (var i = 0; i < targets.length; i++) {
      for (var j = i + 1; j < targets.length; j++) {
        expect(
          _gapBetween(targets[i].rect, targets[j].rect),
          greaterThanOrEqualTo(_minGap),
          reason:
              '${targets[i].name} and ${targets[j].name} are under 24 px '
              'apart $moment',
        );
      }
    }

    final street = FireStationController.streetBand;
    final lowerHalf = Rect.fromLTRB(
      street.left - 400,
      street.center.dy,
      street.right + 400,
      street.bottom,
    );
    for (final car in controller.townHotspots.where(
      (hotspot) => hotspot.kind == TownHotspotKind.car,
    )) {
      expect(
        lowerHalf.top <= car.hitRect.top &&
            car.hitRect.bottom <= lowerHalf.bottom,
        isTrue,
        reason:
            'car ${car.hitRect} leaves the lower half of the street $moment',
      );
    }
  }

  test('the town has clouds, people and cars as Hotspots', () {
    final kinds = controller.townHotspots.map((hotspot) => hotspot.kind);
    expect(kinds.where((kind) => kind == TownHotspotKind.cloud), isNotEmpty);
    expect(kinds.where((kind) => kind == TownHotspotKind.person), isNotEmpty);
    expect(kinds.where((kind) => kind == TownHotspotKind.car), isNotEmpty);
  });

  test('every Hotspot is at least 120x120, 24 px from its neighbours, 140 px '
      'from Home and the Parent Gate, and cars keep to the lower street half, '
      'throughout a full minute of traffic', () {
    expectLayoutHolds('at the start');
    const step = Duration(milliseconds: 50);
    for (var i = 1; i <= 1200; i++) {
      clock.advance(step);
      controller.tick();
      expectLayoutHolds('after ${i * step.inMilliseconds} ms');
    }
  });

  test(
    'the empty points the flow tests tap stay clear of every target and fire',
    () {
      const emptyPoints = [fireStationEmptySky, fireStationEmptyGrass];
      const step = Duration(milliseconds: 100);
      for (var i = 0; i <= 600; i++) {
        for (final point in emptyPoints) {
          for (final target in interactiveTargets()) {
            expect(
              target.rect.contains(point),
              isFalse,
              reason: '$point lands on ${target.name}',
            );
          }
          for (final slot in controller.fireSlots) {
            expect(
              (slot - point).distance,
              greaterThan(FireStationController.fireHitRadius),
              reason: '$point would put out a fire at $slot',
            );
          }
        }
        clock.advance(step);
        controller.tick();
      }
    },
  );

  test('a near-miss tap beside any fire lands on no Hotspot', () {
    for (final slot in controller.fireSlots) {
      for (final point in [slot, slot + const Offset(100, 0)]) {
        for (final hotspot in controller.townHotspots) {
          expect(
            hotspot.contains(point),
            isFalse,
            reason: '$point beside fire $slot lands on a ${hotspot.kind.name}',
          );
        }
        expect(controller.isTruckHit(point), isFalse);
      }
    }
  });

  test(
    'each cloud Hotspot sits on its drifting cloud and covers its drift',
    () {
      for (var i = 0; i < fireStationCloudLayers.length; i++) {
        final art = fireStationCloudArt[i];
        expect(fireStationCloudLayers[i].offset, equals(art.topLeft));
        final cloud = controller.townHotspots
            .where((hotspot) => hotspot.kind == TownHotspotKind.cloud)
            .elementAt(i);
        final driftEnvelope = Rect.fromLTRB(
          art.left - cloudDriftPixels,
          art.top,
          art.right + cloudDriftPixels,
          art.bottom,
        );
        expect(
          cloud.hitRect.inflate(_rounding).expandToInclude(driftEnvelope),
          equals(cloud.hitRect.inflate(_rounding)),
        );
      }
    },
  );

  test('the Fire Truck is about 1.5 to 2 times its earlier 260x154 size', () {
    expect(controller.truckSize.width / 260, inInclusiveRange(1.5, 2));
    expect(controller.truckSize.height / 154, inInclusiveRange(1.5, 2));
  });
}
