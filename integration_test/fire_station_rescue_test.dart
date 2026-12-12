import 'dart:math' as math;

import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:playbox/controllers/fire_station_controller.dart';
import 'package:playbox/controllers/fire_station_hotspots.dart';
import 'package:playbox/flame/fire_station_game.dart';
import 'package:playbox/ports/bundled_ambient_port.dart';
import 'package:playbox/ports/bundled_audio_port.dart';
import 'package:playbox/ports/bundled_rive_actor_port.dart';
import 'package:playbox/ports/bundled_voice_port.dart';
import 'package:playbox/ports/clock.dart';
import 'package:playbox/ports/shared_preferences_settings_store.dart';
import 'package:playbox/ui/playbox_app.dart';
import 'package:playbox/ui/storybook_fade.dart';

const List<String> _rescueRiveFiles = [
  'assets/rive/fire_truck.riv',
  'assets/rive/bear_cub.riv',
  'assets/rive/kitten.riv',
];

const Duration _shotHold = Duration(milliseconds: 2500);

/// Opens on the house fire, so the cat tree follows, and keeps the real
/// random for the Road Stops.
class _HouseFireFirstRandom implements math.Random {
  final math.Random _inner = math.Random(47);

  @override
  bool nextBool() => false;

  @override
  double nextDouble() => _inner.nextDouble();

  @override
  int nextInt(int max) => _inner.nextInt(max);
}

class _Rescue {
  _Rescue(this.tester, this.game, this.gameFinder);

  final WidgetTester tester;
  final FireStationGame game;
  final Finder gameFinder;

  FireStationController get controller => game.controller;

  Offset toScreen(Offset worldPoint) {
    final origin = tester.getTopLeft(gameFinder);
    final local = game.camera.localToGlobal(
      Vector2(worldPoint.dx, worldPoint.dy),
    );
    return origin + Offset(local.x, local.y);
  }

  Future<void> pumpFor(Duration duration) async {
    final end = DateTime.now().add(duration);
    while (DateTime.now().isBefore(end)) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  Future<void> pumpUntil(
    String label,
    bool Function() condition, {
    Duration timeout = const Duration(seconds: 30),
  }) async {
    final end = DateTime.now().add(timeout);
    while (!condition()) {
      if (DateTime.now().isAfter(end)) {
        fail(
          'Timed out waiting for $label in ${controller.rescuePhase} '
          'at ${controller.activeSite}.',
        );
      }
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  // An external watcher on the test log takes a simulator screenshot when it
  // sees this marker, so the scene must hold still on screen for a moment.
  Future<void> shot(String name, {Duration hold = _shotHold}) async {
    debugPrint('[shot] $name');
    await pumpFor(hold);
  }

  Future<void> tapAt(Offset worldPoint) async {
    await tester.tapAt(toScreen(worldPoint));
    await tester.pump(const Duration(milliseconds: 50));
  }

  Future<void> dispatchAndSendTruck(RescueSiteKind site) async {
    await pumpUntil(
      'the alarm',
      () => controller.rescuePhase == RescuePhase.dispatch,
    );
    expect(controller.activeSite, equals(site));
    expect(controller.needBubble?.site, equals(site));
    await shot('${site.name}-1-dispatch-need-bubble');

    await tapAt(controller.truckPosition);
    expect(controller.rescuePhase, equals(RescuePhase.journey));
  }

  Future<void> clearRoadStops(RescueSiteKind site) async {
    await pumpUntil(
      'the truck to wait at the first Road Stop',
      () =>
          controller.rescuePhase == RescuePhase.journey &&
          !controller.isTruckDriving,
    );
    expect(controller.roadStops, hasLength(2));
    await shot(
      '${site.name}-2-road-stop-${controller.roadStops.first.kind.name}',
    );

    final end = DateTime.now().add(const Duration(seconds: 30));
    while (controller.rescuePhase == RescuePhase.journey) {
      if (DateTime.now().isAfter(end)) fail('The Journey never reached $site.');
      final inView = controller.roadStops.where(
        (stop) =>
            !stop.isCleared && controller.cameraView.contains(stop.position),
      );
      for (final stop in inView.toList()) {
        await tester.tapAt(toScreen(stop.position));
      }
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(controller.rescuePhase, equals(RescuePhase.rescueSite));
    expect(controller.activeSite, equals(site));
  }

  Future<void> waitForRescueeRive(String assetPath) => pumpUntil(
    '$assetPath to show',
    () =>
        game.rescueeSlot?.contract.assetPath == assetPath &&
        (game.rescueeSlot?.isShowingRive ?? false),
    timeout: const Duration(seconds: 10),
  );

  Future<void> sprayOutFlames() async {
    expect(controller.houseFlames, hasLength(3));
    for (final flame in controller.houseFlames) {
      final finger = await tester.startGesture(toScreen(flame.position));
      await pumpUntil(
        'the flame at ${flame.position} to go out',
        () => flame.isOut,
        timeout: const Duration(seconds: 5),
      );
      await finger.up();
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  Future<void> dragLadderToBranch() async {
    final foot = controller.ladderHitRect.center;
    final finger = await tester.startGesture(toScreen(foot));
    await tester.pump(const Duration(milliseconds: 50));
    const steps = 12;
    final rise = FireStationController.ladderDragTravel * 1.1;
    for (var i = 1; i <= steps; i++) {
      await finger.moveTo(toScreen(foot - Offset(0, rise * i / steps)));
      await tester.pump(const Duration(milliseconds: 50));
    }
    await finger.up();
    await tester.pump(const Duration(milliseconds: 50));
  }

  Future<void> watchReturn(RescueSiteKind site, TruckRider rider) async {
    await pumpUntil(
      'the rider to climb into the cab',
      () => controller.truckRider == rider,
      timeout: const Duration(seconds: 10),
    );
    await pumpFor(const Duration(milliseconds: 1500));
    expect(controller.truckRider, equals(rider));
    expect(controller.isTruckDriving, isTrue);
    await shot(
      '${site.name}-5-drive-home-rider-${rider.name}',
      hold: const Duration(milliseconds: 1500),
    );

    await pumpUntil(
      'the goodbye wave',
      () => controller.rescuee?.pose == RescueePose.wave,
      timeout: const Duration(seconds: 15),
    );
    await shot(
      '${site.name}-6-wave-goodbye',
      hold: const Duration(milliseconds: 1200),
    );

    await pumpUntil(
      'Station Time',
      () => controller.rescuePhase == RescuePhase.stationTime,
      timeout: const Duration(seconds: 10),
    );
    expect(controller.activeSite, isNull);
    expect(controller.truckDirt, equals(1));
  }
}

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'Fire Station plays a full Rescue at the house fire and at the cat tree on the real Rive runtime',
    timeout: const Timeout(Duration(minutes: 5)),
    (tester) async {
      binding.framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;
      final logLines = <String>[];
      final originalDebugPrint = debugPrint;
      debugPrint = (message, {wrapWidth}) {
        if (message != null) logLines.add(message);
        originalDebugPrint(message, wrapWidth: wrapWidth);
      };
      addTearDown(() => debugPrint = originalDebugPrint);

      await SystemChrome.setPreferredOrientations([
        DeviceOrientation.landscapeLeft,
        DeviceOrientation.landscapeRight,
      ]);
      final settings = await SharedPreferencesSettingsStore.create();
      final riveActors = await BundledRiveActorPort.create();
      await tester.pumpWidget(
        PlayboxApp(
          audio: const BundledAudioPort(),
          ambient: const BundledAmbientPort(),
          voice: BundledVoicePort(),
          clock: const SystemClock(),
          settings: settings,
          riveActors: riveActors,
          fireStationRandom: _HouseFireFirstRandom(),
        ),
      );
      await tester.pump(const Duration(milliseconds: 500));

      await tester.tap(find.bySemanticsLabel('Fire Station'));
      await tester.pump();
      await tester.pump(
        kStorybookFadeDuration + const Duration(milliseconds: 16),
      );
      final gameFinder = find.byType(GameWidget<FireStationGame>);
      final game = tester.widget<GameWidget<FireStationGame>>(gameFinder).game!;
      final rescue = _Rescue(tester, game, gameFinder);
      final controller = game.controller;
      expect(controller.isSleeping, isFalse);
      expect(controller.rescuePhase, equals(RescuePhase.stationTime));

      await rescue.pumpUntil(
        'the fire truck to show Rive',
        () => game.truckSlot.isShowingRive,
        timeout: const Duration(seconds: 10),
      );

      // House fire with the bear cub.
      await rescue.dispatchAndSendTruck(RescueSiteKind.houseFire);
      await rescue.clearRoadStops(RescueSiteKind.houseFire);
      await rescue.waitForRescueeRive('assets/rive/bear_cub.riv');
      expect(controller.rescuee?.kind, equals(RescueeKind.bearCub));
      expect(controller.rescuee?.pose, equals(RescueePose.waiting));
      await rescue.shot('houseFire-3-cub-in-window');

      await rescue.sprayOutFlames();
      expect(controller.rescuePhase, equals(RescuePhase.returnHome));
      expect(controller.needBubble, isNull);
      await rescue.shot(
        'houseFire-4-cub-cheers',
        hold: const Duration(milliseconds: 800),
      );
      await rescue.watchReturn(RescueSiteKind.houseFire, TruckRider.bearCub);

      await rescue.shot('stationTime-dusty-truck');
      expect(controller.truckDirt, equals(1));

      // Cat tree with the ladder and the kitten, called early by the bell.
      final bell = controller.hotspots.firstWhere(
        (hotspot) => hotspot.kind == StationHotspotKind.bell,
      );
      await rescue.pumpFor(
        FireStationController.bellLockout -
            _shotHold +
            const Duration(milliseconds: 500),
      );
      await rescue.tapAt(bell.position);
      await rescue.dispatchAndSendTruck(RescueSiteKind.catTree);
      await rescue.clearRoadStops(RescueSiteKind.catTree);
      await rescue.waitForRescueeRive('assets/rive/kitten.riv');
      expect(controller.rescuee?.kind, equals(RescueeKind.kitten));
      expect(controller.rescuee?.pose, equals(RescueePose.waiting));
      await rescue.shot('catTree-3-kitten-on-branch');

      await rescue.dragLadderToBranch();
      expect(controller.ladderLift, equals(1));
      expect(controller.rescuePhase, equals(RescuePhase.returnHome));
      debugPrint(
        '[ladder] tip ${controller.ladderTip} branch '
        '${FireStationController.catTreeBranchRect}',
      );
      await rescue.shot(
        'catTree-4-ladder-at-branch-kitten',
        hold: const Duration(milliseconds: 1500),
      );
      await rescue.watchReturn(RescueSiteKind.catTree, TruckRider.kitten);

      expect(game.truckSlot.isShowingRive, isTrue);
      for (final file in _rescueRiveFiles) {
        expect(
          logLines,
          contains('[rive] $file: showing Rive.'),
          reason: '$file did not load under the real Rive runtime.',
        );
      }
      final failures = logLines.where(
        (line) =>
            line.startsWith('[rive]') &&
            _rescueRiveFiles.any(line.contains) &&
            !line.endsWith('showing Rive.'),
      );
      expect(failures, isEmpty);
    },
  );
}
