import 'dart:ui' as ui;

import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_test/flutter_test.dart';
import 'package:playbox/controllers/fire_station_controller.dart';
import 'package:playbox/ports/bundled_rive_actor_port.dart';
import 'package:playbox/ports/rive_actor_contracts.dart';
import 'package:playbox/ports/rive_actor_port.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const contract = RiveActorContracts.bearCub;

  test('the bear cub contract is the shared rescuee contract', () {
    expect(contract.assetPath, equals('assets/rive/bear_cub.riv'));
    expect(contract.artboard, equals('BearCub'));
    expect(contract.artboardSize, equals(const ui.Size(150, 190)));
    expect(contract.stateMachine, equals('BearCubMachine'));
    expect(contract.viewModel, equals('BearCub Data'));
    expect(
      {for (final p in contract.properties) p.name: p.type},
      equals({
        'isSleeping': RivePropertyType.boolean,
        'pose': RivePropertyType.string,
      }),
    );
    expect(
      RescueePose.values.map((pose) => pose.name),
      equals(['waiting', 'cheer', 'wave', 'walk', 'sleeping']),
    );
  });

  test(
    'bear_cub.riv is bundled and satisfies the contract under Factory.flutter',
    () async {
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
      expect(component.size.x, equals(150));
      expect(component.size.y, equals(190));

      for (final pose in RescueePose.values) {
        binding
          ..setBool('isSleeping', pose == RescueePose.sleeping)
          ..setString('pose', pose.name)
          ..apply();
        component.update(0.3);
      }

      final recorder = ui.PictureRecorder();
      component.render(ui.Canvas(recorder));
      final image = await recorder.endRecording().toImage(150, 190);
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      expect(png!.lengthInBytes, greaterThan(500));

      // Each pose gets its own freshly loaded cub advanced by the same time,
      // so only the pose can make the renders differ.
      Future<List<int>> pixelsInPose(RescueePose pose) async {
        final loaded = await port.load(contract);
        final binding = loaded!.binding;
        final component = loaded.component;
        addTearDown(binding.dispose);
        binding
          ..setBool('isSleeping', false)
          ..setString('pose', pose.name)
          ..apply();
        component.update(0.5);
        final recorder = ui.PictureRecorder();
        component.render(ui.Canvas(recorder));
        final image = await recorder.endRecording().toImage(150, 190);
        final rgba = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
        return rgba!.buffer.asUint8List();
      }

      final renders = {
        for (final pose in RescueePose.values) pose: await pixelsInPose(pose),
      };
      for (final a in RescueePose.values) {
        for (final b in RescueePose.values.where((b) => b.index > a.index)) {
          expect(
            renders[a],
            isNot(equals(renders[b])),
            reason: 'pose ${a.name} and pose ${b.name} must look different',
          );
        }
      }
    },
  );
}
