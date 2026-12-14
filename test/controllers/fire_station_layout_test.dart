import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:playbox/controllers/fire_station_controller.dart';
import 'package:playbox/controllers/fire_station_hotspots.dart';
import 'package:playbox/controllers/parent_settings_controller.dart';
import 'package:playbox/flame/fire_station_scenery.dart';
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
    );
    addTearDown(() {
      controller.dispose();
      parentSettings.dispose();
    });
  });

  List<_Target> interactiveTargets() {
    return [
      (name: 'Fire Truck', rect: controller.truckHitRect),
      for (final (i, hotspot) in controller.hotspots.indexed)
        (name: '${hotspot.kind.name} $i', rect: hotspot.hitRect),
    ];
  }

  void expectLayoutHolds(String moment) {
    final onScreen = -controller.cameraView.topLeft;
    final targets = [
      for (final target in interactiveTargets())
        (name: target.name, rect: target.rect.shift(onScreen)),
    ];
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
  }

  test('every Hotspot is at least 120x120, 24 px from its neighbours, and '
      '140 px from Home and the Parent Gate', () {
    expectLayoutHolds('at the start');
  });

  test('the empty points the flow tests tap stay clear of every target', () {
    for (final point in [fireStationEmptySky, fireStationEmptyGrass]) {
      for (final target in interactiveTargets()) {
        expect(
          target.rect.contains(point),
          isFalse,
          reason: '$point lands on ${target.name}',
        );
      }
    }
  });

  test(
    'each cloud Hotspot sits on its drifting cloud and covers its drift',
    () {
      for (var i = 0; i < fireStationCloudLayers.length; i++) {
        final art = fireStationCloudArt[i];
        expect(fireStationCloudLayers[i].offset, equals(art.topLeft));
        final cloud = controller.hotspots
            .where((hotspot) => hotspot.kind == StationHotspotKind.cloud)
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

  test('the World is wider than the viewport, with the station at its left '
      'end and the road running out past it to the far end', () {
    final world = Offset.zero & FireStationController.worldSize;
    final station = FireStationController.stationRect;
    final road = FireStationController.roadBand;

    expect(world.width, greaterThan(controller.viewportSize.width * 2));
    expect(world.height, equals(controller.viewportSize.height));
    expect(station.left, inInclusiveRange(0, 300));
    expect(road.left, lessThanOrEqualTo(station.left));
    expect(road.right, equals(world.right));
    expect(
      road.right,
      greaterThan(station.right + controller.viewportSize.width),
    );
    expect((station.bottom - road.top).abs(), lessThanOrEqualTo(1));
  });

  test('the camera holds still on the station, inside the World', () {
    final view = controller.cameraView;
    final world = Offset.zero & FireStationController.worldSize;

    expect(view.size, equals(controller.viewportSize));
    expect(view.left, greaterThanOrEqualTo(0));
    expect(world.expandToInclude(view), equals(world));
    expect(view.expandToInclude(FireStationController.stationRect), view);
    for (var i = 0; i < 20; i++) {
      clock.advance(const Duration(seconds: 1));
      controller.tick();
    }
    expect(controller.cameraView, equals(view));
  });

  test('the Fire Truck parks in the open bay with its wheels on the asphalt '
      'and its nozzle on the truck', () {
    final bay = FireStationController.bayRect;
    final asphalt = FireStationController.roadAsphalt;

    expect(
      FireStationController.stationRect.expandToInclude(bay),
      FireStationController.stationRect,
    );
    expect(bay.contains(controller.truckPosition), isTrue);
    expect(
      controller.truckGroundY,
      inInclusiveRange(asphalt.top + 16, asphalt.bottom),
    );
    expect(controller.truckHitRect.contains(controller.nozzlePosition), isTrue);
  });

  test('the road is pavement along its top edge and asphalt below it', () {
    final road = FireStationController.roadBand;
    final asphalt = FireStationController.roadAsphalt;

    expect(road.expandToInclude(asphalt), equals(road));
    expect(asphalt.bottom, equals(road.bottom));
    expect(asphalt.top, greaterThan(road.top));
  });

  test('the Fire Truck is about 1.5 to 2 times its earlier 260x154 size', () {
    expect(controller.truckSize.width / 260, inInclusiveRange(1.5, 2));
    expect(controller.truckSize.height / 154, inInclusiveRange(1.5, 2));
  });
}
