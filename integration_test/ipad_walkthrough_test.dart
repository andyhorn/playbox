import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:playbox/controllers/airplane_sky_controller.dart';
import 'package:playbox/controllers/construction_controller.dart';
import 'package:playbox/controllers/find_activity_controller.dart';
import 'package:playbox/controllers/fire_map_flow.dart';
import 'package:playbox/controllers/move_and_go_controller.dart';
import 'package:playbox/flame/airplane_sky_game.dart';
import 'package:playbox/flame/construction_game.dart';
import 'package:playbox/flame/count_play_game.dart';
import 'package:playbox/flame/find_activity_game.dart';
import 'package:playbox/flame/fire_alarm_game.dart';
import 'package:playbox/flame/move_and_go_game.dart';
import 'package:playbox/flame/playbox_activity_game.dart';
import 'package:playbox/flame/shape_sorter_game.dart';
import 'package:playbox/main.dart' as app;
import 'package:playbox/ui/dig_site_stage.dart';
import 'package:playbox/ui/home_button.dart';
import 'package:playbox/ui/move_and_go_stage.dart';
import 'package:playbox/ui/parent_gate_button.dart';
import 'package:playbox/ui/speaker_button.dart';
import 'package:playbox/ui/storybook_fade.dart';
import 'package:playbox/worlds/world_assets.dart';
import 'package:playbox/worlds/world_definition.dart';
import 'package:shared_preferences/shared_preferences.dart';

const List<String> _allDestinationLabels = [
  'Fire Station',
  'Dig Site',
  'Airplane Sky',
  'Shape Sorter',
  'Move & Go',
  'Letter Find',
  'Number Find',
  'Count Play',
];

Offset _toScreen(
  WidgetTester tester,
  FlameGame game,
  Finder gameFinder,
  Offset worldPoint,
) {
  final origin = tester.getTopLeft(gameFinder);
  final local = game.camera.localToGlobal(
    Vector2(worldPoint.dx, worldPoint.dy),
  );
  return origin + Offset(local.x, local.y);
}

String _semanticsLabelForDirection(MoveDirection direction) =>
    switch (direction) {
      MoveDirection.left => 'Go Left',
      MoveDirection.right => 'Go Right',
      MoveDirection.up => 'Jump Up',
      MoveDirection.down => 'Duck Down',
    };

void _expectEightCardHomeHub() {
  expect(find.byType(Text), findsNothing);
  for (final label in _allDestinationLabels) {
    expect(find.bySemanticsLabel(label), findsOneWidget);
  }
  expect(find.byType(ParentGateButton), findsOneWidget);

  final cardArt = {
    for (final world in WorldId.values) WorldAssets.homeCardImageAsset(world),
  };
  final images = find
      .byType(Image)
      .evaluate()
      .map((e) => e.widget)
      .cast<Image>();
  final renderedCardArt = [
    for (final image in images)
      if (image.image case AssetImage(:final assetName)
          when cardArt.contains(assetName))
        assetName,
  ];
  expect(renderedCardArt, hasLength(cardArt.length));
}

Future<void> _pumpFade(WidgetTester tester) {
  return tester.pump(kStorybookFadeDuration + const Duration(milliseconds: 16));
}

Future<void> _tapHomeTwiceToReturn(WidgetTester tester) async {
  final homeButton = find.byType(HomeButton);
  await tester.tap(homeButton);
  await tester.pump(const Duration(milliseconds: 100));
  await tester.tap(homeButton);
  await tester.pump();
  await _pumpFade(tester);
  _expectEightCardHomeHub();
}

Future<void> _openParentCorner(WidgetTester tester) async {
  final gateHold = await tester.startGesture(
    tester.getCenter(find.byType(ParentGateButton)),
  );
  await tester.pump(const Duration(milliseconds: 3200));
  await gateHold.up();
  await tester.pump(const Duration(milliseconds: 200));
  expect(find.text('Parent Corner'), findsOneWidget);
}

Future<void> _ensureSettingsChannelReady() async {
  try {
    await SharedPreferences.getInstance();
  } on PlatformException {
    // Allow running this walkthrough headless on flutter-tester where native
    // iOS/macOS SharedPreferences channels are not registered.
    SharedPreferences.setMockInitialValues({});
  }
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'Playbox runs cleanly in landscape across all 8 destinations, two-tap Home return, Parent Gate, Parent Corner, Quiet Mode, and Wind-Down',
    (tester) async {
      await _ensureSettingsChannelReady();
      await app.main();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      final mediaQuery = tester.element(find.bySemanticsLabel('Fire Station'));
      final viewport = MediaQuery.sizeOf(mediaQuery);
      expect(viewport.width, greaterThan(viewport.height));
      _expectEightCardHomeHub();

      // 1. Fire Station World
      await tester.tap(find.bySemanticsLabel('Fire Station'));
      await tester.pump();
      await _pumpFade(tester);

      final fireGameFinder = find.byType(GameWidget<FireAlarmGame>);
      final fireGame = tester
          .widget<GameWidget<FireAlarmGame>>(fireGameFinder)
          .game!;
      final fireController = fireGame.flow.controller;
      expect(fireGame.flow.phase, equals(FireMapPhase.map));
      expect(fireGame.flow.pins, isNotEmpty);

      final pinScreen = _toScreen(
        tester,
        fireGame,
        fireGameFinder,
        fireGame.flow.pins.first.position,
      );
      await tester.tapAt(pinScreen);
      await tester.pump(const Duration(milliseconds: 100));
      expect(fireGame.flow.phase, equals(FireMapPhase.driving));

      // A tap while driving skips ahead to the Alarm.
      await tester.tapAt(pinScreen);
      await tester.pump(const Duration(milliseconds: 100));
      expect(fireGame.flow.phase, equals(FireMapPhase.alarm));
      expect(fireController.activeFires.length, inInclusiveRange(2, 3));

      final firstFire = fireController.activeFires.first;
      await tester.tapAt(
        _toScreen(tester, fireGame, fireGameFinder, firstFire.position),
      );
      await tester.pump(const Duration(milliseconds: 100));
      expect(fireController.activeFires, isNot(contains(firstFire)));
      expect(fireController.alarmExtinguishedCount, equals(1));

      if (fireController.activeFires.isNotEmpty) {
        final nextFire = fireController.activeFires.first;
        final nozzleScreen = _toScreen(
          tester,
          fireGame,
          fireGameFinder,
          fireController.nozzlePosition,
        );
        final nextFireScreen = _toScreen(
          tester,
          fireGame,
          fireGameFinder,
          nextFire.position,
        );
        final sprayDrag = await tester.startGesture(nozzleScreen);
        await tester.pump(const Duration(milliseconds: 20));
        await sprayDrag.moveTo(nextFireScreen);
        await tester.pump(const Duration(milliseconds: 60));
        await sprayDrag.up();
        await tester.pump(const Duration(milliseconds: 100));
        expect(fireController.activeFires, isNot(contains(nextFire)));
      }

      // Confirm accidental single tap on Home arms without exiting, and a
      // second tap returns cleanly to the Home Hub.
      await tester.tap(find.byType(HomeButton));
      await tester.pump(const Duration(milliseconds: 100));
      expect(fireGameFinder, findsOneWidget);

      await tester.tap(find.byType(HomeButton));
      await tester.pump();
      await _pumpFade(tester);
      _expectEightCardHomeHub();

      // 2. Dig Site World
      await tester.tap(find.bySemanticsLabel('Dig Site'));
      await tester.pump();
      await _pumpFade(tester);

      final digSiteGame = tester
          .widget<GameWidget<ConstructionGame>>(
            find.byType(GameWidget<ConstructionGame>),
          )
          .game!;
      expect(
        digSiteGame.controller.activeVehicle,
        equals(ConstructionVehicle.excavator),
      );

      final initialVehicleX = digSiteGame.controller.vehicleX;
      final driveRight = await tester.startGesture(
        tester.getCenter(find.bySemanticsLabel('Drive Right')),
      );
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      await driveRight.up();
      await tester.pump(const Duration(milliseconds: 50));
      expect(digSiteGame.controller.facingRight, isTrue);
      expect(digSiteGame.controller.vehicleX, greaterThan(initialVehicleX));

      await tester.tap(find.bySemanticsLabel('Vehicle Action'));
      await tester.pump(const Duration(milliseconds: 80));
      expect(digSiteGame.controller.isReacting, isTrue);

      await tester.tap(find.bySemanticsLabel('Dump Truck'));
      await tester.pump(const Duration(milliseconds: 80));
      expect(
        digSiteGame.controller.activeVehicle,
        equals(ConstructionVehicle.dumpTruck),
      );

      await tester.tap(find.bySemanticsLabel('Vehicle Action'));
      await tester.pump(const Duration(milliseconds: 80));
      expect(digSiteGame.controller.isDumpTruckLoaded, isTrue);

      await tester.tap(find.bySemanticsLabel('Vehicle Action'));
      await tester.pump(const Duration(milliseconds: 80));
      expect(digSiteGame.controller.isDumpTruckLoaded, isFalse);

      await tester.tap(find.bySemanticsLabel('Crane'));
      await tester.pump(const Duration(milliseconds: 80));
      expect(
        digSiteGame.controller.activeVehicle,
        equals(ConstructionVehicle.crane),
      );

      await tester.tap(find.bySemanticsLabel('Vehicle Action'));
      await tester.pump(const Duration(milliseconds: 80));
      expect(digSiteGame.controller.craneStackHeight, equals(1));
      expect(find.byType(VehicleSwitcherBar), findsOneWidget);
      expect(find.byType(DriveControlPad), findsOneWidget);
      expect(find.byType(VehicleActionButton), findsOneWidget);

      await _tapHomeTwiceToReturn(tester);

      // 3. Airplane Sky World
      await tester.tap(find.bySemanticsLabel('Airplane Sky'));
      await tester.pump();
      await _pumpFade(tester);

      final airplaneGameFinder = find.byType(GameWidget<AirplaneSkyGame>);
      final airplaneGame = tester
          .widget<GameWidget<AirplaneSkyGame>>(airplaneGameFinder)
          .game!;
      expect(find.byType(Text), findsNothing);
      expect(airplaneGame.controller.targets, isNotEmpty);

      final initialPlanePos = airplaneGame.controller.airplanePosition;
      expect(
        (initialPlanePos - AirplaneSkyController.defaultAirplanePosition)
            .distance,
        lessThan(12.0),
      );
      expect(find.bySemanticsLabel('Fly the Plane'), findsOneWidget);

      final skyCenter = tester.getCenter(
        find.bySemanticsLabel('Fly the Plane'),
      );
      final climbGesture = await tester.startGesture(skyCenter);
      await climbGesture.moveTo(
        _toScreen(
          tester,
          airplaneGame,
          airplaneGameFinder,
          const Offset(683, 260),
        ),
      );
      for (var i = 0; i < 12; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      await climbGesture.up();
      await tester.pump(const Duration(milliseconds: 50));
      expect(
        airplaneGame.controller.airplanePosition.dx,
        greaterThan(initialPlanePos.dx),
      );
      expect(
        airplaneGame.controller.airplanePosition.dy,
        lessThan(initialPlanePos.dy),
      );

      await tester.tapAt(
        _toScreen(
          tester,
          airplaneGame,
          airplaneGameFinder,
          airplaneGame.controller.airplanePosition,
        ),
      );
      await tester.pump(const Duration(milliseconds: 80));
      expect(airplaneGame.controller.isBarrelRolling, isTrue);

      await _tapHomeTwiceToReturn(tester);

      // 4. Shape Sorter Activity
      await tester.tap(find.bySemanticsLabel('Shape Sorter'));
      await tester.pump();
      await _pumpFade(tester);

      final sorterGameFinder = find.byType(GameWidget<ShapeSorterGame>);
      final sorterGame = tester
          .widget<GameWidget<ShapeSorterGame>>(sorterGameFinder)
          .game!;
      expect(find.byType(Text), findsNothing);
      expect(sorterGame.controller.pieces, hasLength(3));
      expect(sorterGame.controller.cutouts, hasLength(3));

      final piece = sorterGame.controller.pieces.first;
      final matchingCutout = sorterGame.controller.cutoutFor(piece.shape);

      final pieceScreen = _toScreen(
        tester,
        sorterGame,
        sorterGameFinder,
        piece.position,
      );
      await tester.tapAt(pieceScreen);
      await tester.pump(const Duration(milliseconds: 80));
      expect(sorterGame.controller.hintedCutoutShape, equals(piece.shape));

      final cutoutScreen = _toScreen(
        tester,
        sorterGame,
        sorterGameFinder,
        matchingCutout.position,
      );
      final dragShape = await tester.startGesture(pieceScreen);
      await tester.pump(const Duration(milliseconds: 30));
      await dragShape.moveTo(cutoutScreen);
      await tester.pump(const Duration(milliseconds: 60));
      await dragShape.up();
      await tester.pump(const Duration(milliseconds: 80));
      expect(sorterGame.controller.matchedCount, equals(1));
      expect(sorterGame.controller.cutoutFor(piece.shape).isFilled, isTrue);

      await _tapHomeTwiceToReturn(tester);

      // 5. Move & Go Activity + Parent Gate + Parent Corner + Quiet Mode + Wind-Down
      await tester.tap(find.bySemanticsLabel('Move & Go'));
      await tester.pump();
      await _pumpFade(tester);

      final moveGameFinder = find.byType(GameWidget<MoveAndGoGame>);
      final moveGame = tester
          .widget<GameWidget<MoveAndGoGame>>(moveGameFinder)
          .game!;
      expect(find.byType(Text), findsNothing);
      expect(find.byType(DirectionalArrowButton), findsOneWidget);

      final promptedDirection = moveGame.controller.currentDirection;
      await tester.tap(
        find.bySemanticsLabel(_semanticsLabelForDirection(promptedDirection)),
      );
      await tester.pump(const Duration(milliseconds: 80));
      expect(moveGame.controller.completedStreak, equals(1));

      // Confirm short tap on Parent Gate does not open Parent Corner.
      await tester.tap(find.byType(ParentGateButton));
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('Parent Corner'), findsNothing);

      // Complete 3.0s hold on Parent Gate to open Parent Corner.
      final gateHold = await tester.startGesture(
        tester.getCenter(find.byType(ParentGateButton)),
      );
      await tester.pump(const Duration(milliseconds: 3200));
      await gateHold.up();
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('Parent Corner'), findsOneWidget);

      // Verify Quiet Mode toggle propagates to the active stage and resets cleanly.
      final quietModeSwitch = find.text('Quiet Mode');
      expect(moveGame.controller.isQuietMode, isFalse);
      await tester.tap(quietModeSwitch);
      await tester.pump(const Duration(milliseconds: 120));
      expect(moveGame.controller.isQuietMode, isTrue);

      await tester.tap(quietModeSwitch);
      await tester.pump(const Duration(milliseconds: 120));
      expect(moveGame.controller.isQuietMode, isFalse);

      // Verify Wind-Down Sleep Now hides Move & Go controls and Wake Up restores them.
      await tester.tap(find.text('Sleep Now'));
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('Wake Up'), findsOneWidget);
      expect(moveGame.controller.isSleeping, isTrue);
      expect(find.byType(DirectionalArrowButton), findsNothing);

      await tester.tap(find.text('Wake Up'));
      await tester.pump(const Duration(milliseconds: 200));
      expect(moveGame.controller.isSleeping, isFalse);
      expect(find.byType(DirectionalArrowButton), findsOneWidget);

      await tester.tap(find.byTooltip('Close Parent Corner'));
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('Parent Corner'), findsNothing);

      await _tapHomeTwiceToReturn(tester);

      // 6. Letter Find Activity + Parent Corner Activity controls
      await tester.tap(find.bySemanticsLabel('Letter Find'));
      await tester.pump();
      await _pumpFade(tester);
      await tester.pump(const Duration(milliseconds: 100));

      final letterGameFinder = find.byType(GameWidget<PlayboxActivityGame>);
      final letterGame =
          tester.widget<GameWidget<PlayboxActivityGame>>(letterGameFinder).game!
              as FindActivityGame;
      expect(find.byType(Text), findsNothing);
      expect(find.byType(SpeakerButton), findsOneWidget);
      expect(letterGame.controller.mode, equals(FindActivityMode.letters));
      expect(letterGame.choiceTiles, hasLength(3));

      await tester.tap(find.bySemanticsLabel('Replay prompt'));
      await tester.pump(const Duration(milliseconds: 80));

      // Verify Parent Corner Activity controls live-apply on close.
      await _openParentCorner(tester);
      await tester.ensureVisible(find.text('Aa'));
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tap(find.text('Aa'));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.ensureVisible(find.byTooltip('Close Parent Corner'));
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tap(find.byTooltip('Close Parent Corner'));
      await tester.pump(const Duration(milliseconds: 200));
      expect(
        letterGame.controller.letterCase,
        equals(LetterCase.upperAndLower),
      );

      final letterTarget = letterGame.choiceTiles.firstWhere((t) => t.isTarget);
      await tester.tapAt(
        _toScreen(
          tester,
          letterGame,
          letterGameFinder,
          Offset(letterTarget.position.x, letterTarget.position.y),
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));
      expect(
        letterGame.controller.phase,
        equals(FindActivityPhase.celebrating),
      );

      await _tapHomeTwiceToReturn(tester);

      // 7. Number Find Activity
      await tester.tap(find.bySemanticsLabel('Number Find'));
      await tester.pump();
      await _pumpFade(tester);
      await tester.pump(const Duration(milliseconds: 100));

      final numberGameFinder = find.byType(GameWidget<PlayboxActivityGame>);
      final numberGame =
          tester.widget<GameWidget<PlayboxActivityGame>>(numberGameFinder).game!
              as FindActivityGame;
      expect(find.byType(Text), findsNothing);
      expect(numberGame.controller.mode, equals(FindActivityMode.numbers));
      expect(numberGame.choiceTiles, hasLength(3));

      final numberTarget = numberGame.choiceTiles.firstWhere((t) => t.isTarget);
      await tester.tapAt(
        _toScreen(
          tester,
          numberGame,
          numberGameFinder,
          Offset(numberTarget.position.x, numberTarget.position.y),
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));
      expect(
        numberGame.controller.phase,
        equals(FindActivityPhase.celebrating),
      );

      await _tapHomeTwiceToReturn(tester);

      // 8. Count Play Activity
      await tester.tap(find.bySemanticsLabel('Count Play'));
      await tester.pump();
      await _pumpFade(tester);
      await tester.pump(const Duration(milliseconds: 100));

      final countGameFinder = find.byType(GameWidget<PlayboxActivityGame>);
      final countGame =
          tester.widget<GameWidget<PlayboxActivityGame>>(countGameFinder).game!
              as CountPlayGame;
      expect(find.byType(Text), findsNothing);
      expect(countGame.propComponents, isNotEmpty);

      final firstProp = countGame.propComponents.first;
      final propScreen = _toScreen(
        tester,
        countGame,
        countGameFinder,
        Offset(firstProp.position.x, firstProp.position.y),
      );
      final dropZoneScreen = _toScreen(
        tester,
        countGame,
        countGameFinder,
        CountPlayGame.dropZoneCenter,
      );
      final dragProp = await tester.startGesture(propScreen);
      await tester.pump(const Duration(milliseconds: 30));
      await dragProp.moveTo(dropZoneScreen);
      await tester.pump(const Duration(milliseconds: 60));
      await dragProp.up();
      await tester.pump(const Duration(milliseconds: 100));
      expect(countGame.controller.countedCount, equals(1));

      await _tapHomeTwiceToReturn(tester);

      // 9. Starry twilight Wind-Down on Home Hub -> sleeping Activity stage -> Wake Up
      await _openParentCorner(tester);
      await tester.tap(find.text('Sleep Now'));
      await tester.pump(const Duration(milliseconds: 150));
      await tester.tap(find.byTooltip('Close Parent Corner'));
      await tester.pump(const Duration(milliseconds: 200));

      expect(
        find.byKey(const ValueKey('homeHubTwilightStars')),
        findsOneWidget,
      );

      await tester.tap(find.bySemanticsLabel('Letter Find'));
      await tester.pump();
      await _pumpFade(tester);
      await tester.pump(const Duration(milliseconds: 100));

      final sleepingActivityGame = tester
          .widget<GameWidget<PlayboxActivityGame>>(
            find.byType(GameWidget<PlayboxActivityGame>),
          )
          .game!;
      expect(sleepingActivityGame.isSleeping, isTrue);

      await _openParentCorner(tester);
      await tester.tap(find.text('Wake Up'));
      await tester.pump(const Duration(milliseconds: 150));
      await tester.tap(find.byTooltip('Close Parent Corner'));
      await tester.pump(const Duration(milliseconds: 200));
      expect(sleepingActivityGame.isSleeping, isFalse);

      await _tapHomeTwiceToReturn(tester);
    },
  );
}
