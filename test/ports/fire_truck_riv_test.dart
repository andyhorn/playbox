import 'dart:ui' as ui;

import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_test/flutter_test.dart';
import 'package:playbox/controllers/fire_station_controller.dart';
import 'package:playbox/ports/bundled_rive_actor_port.dart';
import 'package:playbox/ports/rive_actor_contracts.dart';
import 'package:playbox/ports/rive_actor_port.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const contract = RiveActorContracts.fireTruck;

  test('the fire truck contract is the Rescue loop truck', () {
    expect(contract.assetPath, equals('assets/rive/fire_truck.riv'));
    expect(contract.artboard, equals('FireTruck'));
    expect(contract.artboardSize, equals(const ui.Size(260, 154)));
    expect(contract.stateMachine, equals('FireTruckMachine'));
    expect(contract.viewModel, equals('FireTruck Data'));
    expect(
      {for (final p in contract.properties) p.name: p.type},
      equals({
        'isSleeping': RivePropertyType.boolean,
        'isSirenOn': RivePropertyType.boolean,
        'honk': RivePropertyType.trigger,
        'isDriving': RivePropertyType.boolean,
        'facingRight': RivePropertyType.boolean,
        'ladderLift': RivePropertyType.number,
        'dirt': RivePropertyType.number,
        'rider': RivePropertyType.string,
      }),
    );
  });

  test('fire_truck.riv is bundled and satisfies the contract under Factory.flutter', () async {
    // Read the bytes before the runtime check, so a missing or broken file
    // fails even on a host without rive_native.
    final raw = await rootBundle.load(contract.assetPath);
    final bytes = raw.buffer.asUint8List();
    expect(bytes.length, greaterThan(1000));
    expect(String.fromCharCodes(bytes.sublist(0, 4)), equals('RIVE'));

    final port = await BundledRiveActorPort.create();
    if (port is! BundledRiveActorPort) {
      markTestSkipped(
        'rive_native is not installed on this host; run '
        '`dart run rive_native:setup --platform macos` to enable.',
      );
      return;
    }

    final actor = await port.load(contract);
    expect(
      actor,
      isNotNull,
      reason:
          'the artboard, state machine, view model or a property is '
          'missing or has the wrong type; see the [rive] log line',
    );
    final binding = actor!.binding;
    final component = actor.component;
    addTearDown(binding.dispose);
    expect(component.size.x, equals(260));
    expect(component.size.y, equals(154));

    for (final rider in TruckRider.values) {
      binding
        ..setBool('isSleeping', false)
        ..setBool('isSirenOn', true)
        ..setBool('isDriving', true)
        ..setBool('facingRight', false)
        ..setNumber('ladderLift', 1)
        ..setNumber('dirt', 1)
        ..setString('rider', rider.name)
        ..fire('honk')
        ..apply();
      component.update(0.2);
    }

    final recorder = ui.PictureRecorder();
    component.render(ui.Canvas(recorder));
    final image = await recorder.endRecording().toImage(260, 154);
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    expect(png!.lengthInBytes, greaterThan(500));

    // Each rider gets its own freshly loaded truck advanced by the same time,
    // so the idle bob cannot make the renders differ on its own.
    Future<List<int>> pixelsWithRider(TruckRider rider) async {
      final loaded = await port.load(contract);
      final binding = loaded!.binding;
      final component = loaded.component;
      addTearDown(binding.dispose);
      binding
        ..setBool('isSleeping', false)
        ..setBool('isSirenOn', false)
        ..setBool('isDriving', false)
        ..setBool('facingRight', true)
        ..setNumber('ladderLift', 0)
        ..setNumber('dirt', 0)
        ..setString('rider', rider.name)
        ..apply();
      component.update(0.5);
      final recorder = ui.PictureRecorder();
      component.render(ui.Canvas(recorder));
      final image = await recorder.endRecording().toImage(260, 154);
      final rgba = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
      return rgba!.buffer.asUint8List();
    }

    final emptyCab = await pixelsWithRider(TruckRider.none);
    final bearCubInCab = await pixelsWithRider(TruckRider.bearCub);
    final kittenInCab = await pixelsWithRider(TruckRider.kitten);
    expect(
      bearCubInCab,
      isNot(equals(emptyCab)),
      reason: 'rider bearCub must draw the bear cub in the cab window',
    );
    expect(
      kittenInCab,
      isNot(equals(emptyCab)),
      reason: 'rider kitten must draw the kitten in the cab window',
    );
    expect(
      kittenInCab,
      isNot(equals(bearCubInCab)),
      reason: 'the kitten and the bear cub must look different in the cab',
    );
  });
}
