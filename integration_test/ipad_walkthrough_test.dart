import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:playbox/controllers/construction_controller.dart';
import 'package:playbox/flame/construction_game.dart';
import 'package:playbox/flame/fire_station_game.dart';
import 'package:playbox/main.dart' as app;
import 'package:playbox/ui/dig_site_stage.dart';
import 'package:playbox/ui/home_hold_button.dart';
import 'package:playbox/ui/parent_gate_button.dart';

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

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'Playbox runs cleanly in landscape across Home Hub, simplified Fire Station, simplified Dig Site, Parent Gate, and Parent Corner',
    (tester) async {
      await app.main();
      await tester.pumpAndSettle();

      final mediaQuery = tester.element(find.bySemanticsLabel('Fire Station'));
      final viewport = MediaQuery.sizeOf(mediaQuery);
      expect(viewport.width, greaterThan(viewport.height));

      await tester.tap(find.bySemanticsLabel('Fire Station'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));

      final fireGameFinder = find.byType(GameWidget<FireStationGame>);
      final fireGame = tester
          .widget<GameWidget<FireStationGame>>(fireGameFinder)
          .game!;
      expect(fireGame.controller.activeFires.length, inInclusiveRange(2, 3));

      final firstFire = fireGame.controller.activeFires.first;
      await tester.tapAt(
        _toScreen(tester, fireGame, fireGameFinder, firstFire.position),
      );
      await tester.pump(const Duration(milliseconds: 100));
      expect(fireGame.controller.isSlotActive(firstFire.slotIndex), isFalse);
      expect(fireGame.controller.waveExtinguishedCount, equals(1));

      if (fireGame.controller.activeFires.isNotEmpty) {
        final nextFire = fireGame.controller.activeFires.first;
        final nozzleScreen = _toScreen(
          tester,
          fireGame,
          fireGameFinder,
          fireGame.controller.nozzlePosition,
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
        expect(fireGame.controller.isSlotActive(nextFire.slotIndex), isFalse);
      }

      final homeHold = await tester.startGesture(
        tester.getCenter(find.byType(HomeHoldButton)),
      );
      await tester.pump(const Duration(milliseconds: 950));
      await homeHold.up();
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel('Dig Site'), findsOneWidget);

      await tester.tap(find.bySemanticsLabel('Dig Site'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));

      final digSiteGame = tester
          .widget<GameWidget<ConstructionGame>>(
            find.byType(GameWidget<ConstructionGame>),
          )
          .game!;
      expect(
        digSiteGame.controller.activeVehicle,
        equals(ConstructionVehicle.excavator),
      );

      final initialX = digSiteGame.controller.vehicleX;
      final driveRight = await tester.startGesture(
        tester.getCenter(find.bySemanticsLabel('Drive Right')),
      );
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      await driveRight.up();
      await tester.pump(const Duration(milliseconds: 50));
      expect(digSiteGame.controller.facingRight, isTrue);
      expect(digSiteGame.controller.vehicleX, greaterThan(initialX));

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

      final gateHold = await tester.startGesture(
        tester.getCenter(find.byType(ParentGateButton)),
      );
      await tester.pump(const Duration(milliseconds: 3200));
      await gateHold.up();
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('Parent Corner'), findsOneWidget);

      await tester.tap(find.text('Sleep Now'));
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('Wake Up'), findsOneWidget);
      expect(digSiteGame.controller.isSleeping, isTrue);
      expect(find.byType(VehicleSwitcherBar), findsNothing);
      expect(find.byType(DriveControlPad), findsNothing);
      expect(find.byType(VehicleActionButton), findsNothing);

      await tester.tap(find.text('Wake Up'));
      await tester.pump(const Duration(milliseconds: 200));
      expect(digSiteGame.controller.isSleeping, isFalse);
      expect(find.byType(VehicleSwitcherBar), findsOneWidget);
      expect(find.byType(DriveControlPad), findsOneWidget);
      expect(find.byType(VehicleActionButton), findsOneWidget);

      await tester.tap(find.byTooltip('Close Parent Corner'));
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('Parent Corner'), findsNothing);
    },
  );
}
