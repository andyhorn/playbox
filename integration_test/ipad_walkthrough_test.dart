import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:playbox/flame/playbox_world_game.dart';
import 'package:playbox/main.dart' as app;
import 'package:playbox/ui/home_hold_button.dart';
import 'package:playbox/ui/parent_gate_button.dart';
import 'package:playbox/worlds/sandbox_definition.dart';
import 'package:playbox/worlds/world_definition.dart';

Offset _toScreen(PlayboxWorldGame game, Offset worldPoint) {
  final global = game.camera.viewport.localToGlobal(
    Vector2(worldPoint.dx, worldPoint.dy),
  );
  return Offset(global.x, global.y);
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'Playbox runs cleanly in landscape across Home Hub, Fire Station, Dig Site, Parent Gate, and Parent Corner',
    (tester) async {
      await app.main();
      await tester.pumpAndSettle();

      final mediaQuery = tester.element(find.bySemanticsLabel('Fire Station'));
      final viewport = MediaQuery.sizeOf(mediaQuery);
      expect(viewport.width, greaterThan(viewport.height));

      await tester.tap(find.bySemanticsLabel('Fire Station'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));

      var game = tester
          .widget<GameWidget<PlayboxWorldGame>>(
            find.byType(GameWidget<PlayboxWorldGame>),
          )
          .game!;
      expect(game.controller.definition.id, equals(WorldId.fireStation));

      final hoseScreen = _toScreen(game, game.controller.toy(ToyId.waterHose).position);
      final flamesScreen = _toScreen(
        game,
        game.controller.hotspot(HotspotId.popupFlames).definition.position,
      );
      final sprayDrag = await tester.startGesture(hoseScreen);
      await tester.pump(const Duration(milliseconds: 20));
      await sprayDrag.moveBy(flamesScreen - hoseScreen);
      await tester.pump(const Duration(milliseconds: 40));
      await sprayDrag.up();
      await tester.pump(const Duration(milliseconds: 100));
      expect(game.controller.hotspot(HotspotId.popupFlames).isActive, isFalse);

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

      game = tester
          .widget<GameWidget<PlayboxWorldGame>>(
            find.byType(GameWidget<PlayboxWorldGame>),
          )
          .game!;
      expect(game.controller.definition.id, equals(WorldId.digSite));

      final coneScreen = _toScreen(
        game,
        game.controller.hotspot(HotspotId.trafficCone).definition.position,
      );
      await tester.tapAt(coneScreen);
      await tester.pump(const Duration(milliseconds: 80));
      expect(
        game.controller.hotspot(HotspotId.trafficCone).isReacting,
        isTrue,
      );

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
      expect(game.controller.isSleeping, isTrue);

      await tester.tap(find.text('Wake Up'));
      await tester.pump(const Duration(milliseconds: 200));
      expect(game.controller.isSleeping, isFalse);

      await tester.tap(find.byTooltip('Close Parent Corner'));
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('Parent Corner'), findsNothing);
    },
  );
}
