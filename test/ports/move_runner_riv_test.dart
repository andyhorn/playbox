import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_test/flutter_test.dart';
import 'package:playbox/controllers/move_and_go_controller.dart';
import 'package:playbox/ports/bundled_rive_actor_port.dart';
import 'package:playbox/ports/rive_actor_contracts.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('move_runner.riv satisfies RiveActorContracts.moveRunner under Factory.flutter', () async {
    for (final contract in [
      RiveActorContracts.moveRunner,
      RiveActorContracts.fireTruck,
    ]) {
      final rawBytes = await rootBundle.load(contract.assetPath);
      expect(rawBytes.lengthInBytes, greaterThan(1000));
      expect(
        String.fromCharCodes(rawBytes.buffer.asUint8List(0, 4)),
        equals('RIVE'),
      );
    }

    final port = await BundledRiveActorPort.create();
    if (port is! BundledRiveActorPort) {
      markTestSkipped(
        'rive_native is not installed on this host; run '
        '`dart run rive_native:setup --platform macos` to enable.',
      );
      return;
    }

    final fireTruck = await port.load(RiveActorContracts.fireTruck);
    expect(fireTruck, isNotNull);
    fireTruck!.binding.dispose();

    final actor = await port.load(RiveActorContracts.moveRunner);
    expect(actor, isNotNull);

    final binding = actor!.binding;
    final component = actor.component;

    expect(component.size.x, equals(220));
    expect(component.size.y, equals(260));

    // Exercise all 13 RunnerPose names, reactionProgress, isSleeping, and bounce.
    for (final pose in RunnerPose.values) {
      binding.setBool('isSleeping', pose == RunnerPose.sleeping);
      binding.setString('pose', pose.name);
      binding.setNumber('reactionProgress', 0.5);
      binding.apply();
      component.update(0.15);
    }

    binding.setBool('isSleeping', false);
    binding.setString('pose', RunnerPose.jogging.name);
    binding.fire('bounce');
    binding.apply();
    component.update(0.1);

    // Render a few representative states to PNG in the system temp dir to
    // verify Factory.flutter canvas rendering produces non-empty output.
    final outDir = Directory.systemTemp.createTempSync('move_runner_preview_');
    try {
      for (final (label, sleeping, pose) in [
        ('jogging', false, RunnerPose.jogging),
        ('jumpUp', false, RunnerPose.jumpUp),
        ('dodgeLeft', false, RunnerPose.dodgeLeft),
        ('duckDown', false, RunnerPose.duckDown),
        ('fallenRubbingHead', false, RunnerPose.fallenRubbingHead),
        ('celebrateDance', false, RunnerPose.celebrateDance),
        ('sleeping', true, RunnerPose.sleeping),
      ]) {
        binding.setBool('isSleeping', sleeping);
        binding.setString('pose', pose.name);
        binding.apply();
        component.update(0.25);

        final recorder = ui.PictureRecorder();
        final canvas = ui.Canvas(recorder);
        component.render(canvas);
        final picture = recorder.endRecording();
        final image = await picture.toImage(220, 260);
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        expect(bytes, isNotNull);
        expect(bytes!.lengthInBytes, greaterThan(500));
        File('${outDir.path}/$label.png')
            .writeAsBytesSync(bytes.buffer.asUint8List());
      }
    } finally {
      outDir.deleteSync(recursive: true);
    }

    binding.dispose();
  });
}
