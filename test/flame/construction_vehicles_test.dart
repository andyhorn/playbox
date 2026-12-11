import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:playbox/controllers/construction_controller.dart';
import 'package:playbox/controllers/parent_settings_controller.dart';
import 'package:playbox/flame/construction_vehicles.dart';
import 'package:playbox/flame/night_tint.dart';
import 'package:playbox/ports/audio_port.dart';
import 'package:playbox/ports/clock.dart';
import 'package:playbox/ports/settings_store.dart';

import '../helpers/raster.dart';

class _FakeClock implements Clock {
  DateTime _now = DateTime(2026, 12, 7, 10);

  void advance(Duration delta) => _now = _now.add(delta);

  @override
  DateTime now() => _now;
}

({
  ConstructionController controller,
  ParentSettingsController parentSettings,
  _FakeClock clock,
})
_createHarness(ConstructionVehicle vehicle) {
  final clock = _FakeClock();
  final parentSettings = ParentSettingsController(
    settings: InMemorySettingsStore(),
    clock: clock,
  );
  final controller = ConstructionController(
    audio: const SilentAudioPort(),
    clock: clock,
    parentSettings: parentSettings,
  )..selectVehicle(vehicle);
  addTearDown(() {
    controller.dispose();
    parentSettings.dispose();
  });
  return (controller: controller, parentSettings: parentSettings, clock: clock);
}

const _blockColors = [
  Color(0xFFD9533F),
  Color(0xFF9BC8DE),
  Color(0xFF7BA674),
  Color(0xFFE9B44C),
];
const _outlineColor = Color(0xFF5A4032);

Future<ByteData> _drawn(VehicleToyComponent toy) => rasterize(
  toy.render,
  width: toy.size.x.toInt(),
  height: toy.size.y.toInt(),
);

Color _colorAt(ByteData bytes, VehicleToyComponent toy, double x, double y) =>
    pixelAt(bytes, toy.size.x.toInt(), Offset(toy.size.x * x, toy.size.y * y));

void main() {
  test(
    'a loaded Dump Truck shows rocks, mirrored when it faces left',
    () async {
      final (:controller, parentSettings: _, clock: _) = _createHarness(
        ConstructionVehicle.dumpTruck,
      );
      final toy = DumpTruckToy(controller: controller, nightness: () => 0);
      const rockX = 0.34;
      const rockY = 0.06;

      final empty = await _drawn(toy);
      expect(_colorAt(empty, toy, rockX, rockY).a, lessThan(1));

      controller.triggerAction();
      final loaded = await _drawn(toy);
      expect(_colorAt(loaded, toy, rockX, rockY).a, equals(1));
      expect(_colorAt(loaded, toy, 1 - rockX, rockY).a, lessThan(1));

      controller
        ..setDriving(DriveDirection.left, active: true)
        ..setDriving(DriveDirection.left, active: false);
      final mirrored = await _drawn(toy);
      expect(_colorAt(mirrored, toy, rockX, rockY).a, lessThan(1));
      expect(_colorAt(mirrored, toy, 1 - rockX, rockY).a, equals(1));
    },
  );

  test('a Dump Truck tilts while it tips and settles afterwards', () async {
    final (:controller, parentSettings: _, :clock) = _createHarness(
      ConstructionVehicle.dumpTruck,
    );
    final toy = DumpTruckToy(controller: controller, nightness: () => 0);
    final width = toy.size.x.toInt();
    final level = litBounds(await _drawn(toy), width);

    controller
      ..triggerAction()
      ..triggerAction();
    expect(controller.isDumpTruckTipping, isTrue);
    expect(litBounds(await _drawn(toy), width), isNot(equals(level)));

    clock.advance(ConstructionController.reactionDuration);
    controller.tick();
    expect(litBounds(await _drawn(toy), width), equals(level));
  });

  test('the Crane hook holds the next block until the stack is full', () async {
    final (:controller, parentSettings: _, :clock) = _createHarness(
      ConstructionVehicle.crane,
    );
    final toy = CraneToy(controller: controller, nightness: () => 0);
    for (var i = 0; i < ConstructionController.maxCraneStackHeight; i++) {
      expect(_colorAt(await _drawn(toy), toy, 0.82, 0.49), equals(_blockColors[i]));
      controller.triggerAction();
      clock.advance(ConstructionController.reactionDuration);
      controller.tick();
    }

    expect(
      controller.craneStackHeight,
      equals(ConstructionController.maxCraneStackHeight),
    );
    expect(_colorAt(await _drawn(toy), toy, 0.82, 0.49).a, lessThan(1));
  });

  test('the Crane lowers its hook block while it reacts', () async {
    final (:controller, parentSettings: _, clock: _) = _createHarness(
      ConstructionVehicle.crane,
    );
    final toy = CraneToy(controller: controller, nightness: () => 0);

    controller.triggerAction();

    final reacting = await _drawn(toy);
    final nextBlock = _blockColors[1];
    expect(_colorAt(reacting, toy, 0.82, 0.56), equals(nextBlock));
  });

  test('rocks and hook blocks follow the fade, not the sleep switch', () async {
    final truck = _createHarness(ConstructionVehicle.dumpTruck);
    final crane = _createHarness(ConstructionVehicle.crane);
    var night = 0.0;
    final truckToy = DumpTruckToy(
      controller: truck.controller,
      nightness: () => night,
    );
    final craneToy = CraneToy(
      controller: crane.controller,
      nightness: () => night,
    );
    const aboveThePlaceholder = 7 / 146;
    const leftOfTheZzzCue = 104 / 230;
    const rocks = [
      (0.20, Color(0xFFA89A8C)),
      (0.34, Color(0xFFC2B5A3)),
      (leftOfTheZzzCue, Color(0xFF8F6F55)),
    ];
    const rockOutlineY = 2 / 146;
    const hookBlockOutlineY = 123 / 276;
    truck.controller.triggerAction();
    truck.parentSettings.triggerWindDownNow();
    crane.parentSettings.triggerWindDownNow();

    for (night in [0.0, 0.5, 1.0]) {
      final outline = isSameColorAs(nightTintColor(_outlineColor, night));
      final truckPixels = await _drawn(truckToy);
      for (final (rockX, color) in rocks) {
        expect(
          _colorAt(truckPixels, truckToy, rockX, aboveThePlaceholder),
          isSameColorAs(nightTintColor(color, night)),
          reason: 'rock at $rockX, night $night',
        );
      }
      expect(_colorAt(truckPixels, truckToy, 0.20, rockOutlineY), outline);

      final cranePixels = await _drawn(craneToy);
      expect(
        _colorAt(cranePixels, craneToy, 0.82, 0.49),
        isSameColorAs(nightTintColor(_blockColors.first, night)),
        reason: 'hook block at $night',
      );
      expect(_colorAt(cranePixels, craneToy, 0.82, hookBlockOutlineY), outline);
    }
  });

  test('every vehicle shows its Zzz cue only while asleep', () async {
    for (final vehicle in ConstructionVehicle.values) {
      final (:controller, :parentSettings, clock: _) = _createHarness(vehicle);
      final toy = switch (vehicle) {
        ConstructionVehicle.excavator => ExcavatorToy(
          controller: controller,
          nightness: () => 0,
        ),
        ConstructionVehicle.dumpTruck => DumpTruckToy(
          controller: controller,
          nightness: () => 0,
        ),
        ConstructionVehicle.crane => CraneToy(
          controller: controller,
          nightness: () => 0,
        ),
      };
      const aboveThePlaceholder = 6.0;
      final cuePoint = Offset(toy.size.x / 2, aboveThePlaceholder);
      Future<double> cueAlpha() async =>
          pixelAt(await _drawn(toy), toy.size.x.toInt(), cuePoint).a;

      expect(await cueAlpha(), equals(0), reason: vehicle.name);
      parentSettings.triggerWindDownNow();
      expect(await cueAlpha(), greaterThan(0), reason: vehicle.name);
    }
  });
}
