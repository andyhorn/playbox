import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:playbox/controllers/parent_settings_controller.dart';
import 'package:playbox/flame/construction_game.dart';
import 'package:playbox/flame/dig_site_backdrop.dart';
import 'package:playbox/flame/fire_station_backdrop.dart';
import 'package:playbox/flame/fire_station_game.dart';
import 'package:playbox/ports/audio_port.dart';
import 'package:playbox/ports/clock.dart';
import 'package:playbox/ports/settings_store.dart';
import 'package:playbox/ui/dig_site_stage.dart';
import 'package:playbox/ui/fire_station_stage.dart';
import 'package:playbox/ui/home_hold_button.dart';
import 'package:playbox/ui/world_stage_view.dart';
import 'package:playbox/worlds/world_definition.dart';

class _FakeClock implements Clock {
  _FakeClock(this._now);

  DateTime _now;

  void advance(Duration delta) {
    _now = _now.add(delta);
  }

  @override
  DateTime now() => _now;
}

class _TestStageShell extends StatelessWidget {
  const _TestStageShell({
    required this.worldId,
    required this.clock,
    required this.settings,
    required this.parentSettings,
    required this.onReturnHome,
  });

  final WorldId worldId;
  final Clock clock;
  final SettingsStore settings;
  final ParentSettingsController parentSettings;
  final VoidCallback onReturnHome;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      home: WorldStageView(
        world: WorldRegistry.byId(worldId),
        clock: clock,
        settings: settings,
        parentSettings: parentSettings,
        audio: const SilentAudioPort(),
        onReturnHome: onReturnHome,
      ),
    );
  }
}

void main() {
  testWidgets(
    'WorldStageView routes Fire Station through FireStationStageHost with top-left HomeHoldButton',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1366, 1024));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final clock = _FakeClock(DateTime(2026, 12, 7, 9, 0));
      final settings = InMemorySettingsStore();
      final parentSettings = ParentSettingsController(
        settings: settings,
        clock: clock,
      );
      addTearDown(parentSettings.dispose);

      var returnedHome = false;
      await tester.pumpWidget(
        MaterialApp(
          home: WorldStageView(
            world: WorldRegistry.byId(WorldId.fireStation),
            clock: clock,
            settings: settings,
            parentSettings: parentSettings,
            audio: const SilentAudioPort(),
            onReturnHome: () => returnedHome = true,
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(find.byType(FireStationStageHost), findsOneWidget);
      expect(find.byType(FireStationStage), findsOneWidget);
      expect(find.byType(DigSiteStageHost), findsNothing);

      final game = tester
          .widget<GameWidget<FireStationGame>>(
            find.byType(GameWidget<FireStationGame>),
          )
          .game!;
      expect(game.world.children.whereType<FireStationBackdrop>(), isNotEmpty);
      expect(game.world.children.whereType<FireTruckComponent>(), hasLength(1));
      expect(game.world.children.whereType<FireSlotComponent>(), hasLength(6));

      final homeButton = find.byType(HomeHoldButton);
      expect(homeButton, findsOneWidget);
      final topLeft = tester.getTopLeft(homeButton);
      expect(topLeft.dx, equals(16.0));
      expect(topLeft.dy, equals(16.0));

      final gesture = await tester.startGesture(tester.getCenter(homeButton));
      await tester.pump();
      clock.advance(const Duration(milliseconds: 800));
      await tester.pump(const Duration(milliseconds: 16));
      await gesture.up();
      await tester.pump();

      expect(returnedHome, isTrue);
    },
  );

  testWidgets(
    'WorldStageView routes Dig Site through DigSiteStageHost and swaps cleanly when WorldId changes',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1366, 1024));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final clock = _FakeClock(DateTime(2026, 12, 7, 9, 0));
      final settings = InMemorySettingsStore();
      final parentSettings = ParentSettingsController(
        settings: settings,
        clock: clock,
      );
      addTearDown(parentSettings.dispose);

      await tester.pumpWidget(
        _TestStageShell(
          worldId: WorldId.fireStation,
          clock: clock,
          settings: settings,
          parentSettings: parentSettings,
          onReturnHome: () {},
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.byType(FireStationStageHost), findsOneWidget);

      await tester.pumpWidget(
        _TestStageShell(
          worldId: WorldId.digSite,
          clock: clock,
          settings: settings,
          parentSettings: parentSettings,
          onReturnHome: () {},
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(find.byType(FireStationStageHost), findsNothing);
      expect(find.byType(DigSiteStageHost), findsOneWidget);
      expect(find.byType(DigSiteStage), findsOneWidget);

      final game = tester
          .widget<GameWidget<ConstructionGame>>(
            find.byType(GameWidget<ConstructionGame>),
          )
          .game!;
      expect(game.controller.viewportSize, equals(const Size(1366, 1024)));
      expect(game.world.children.whereType<DigSiteBackdrop>(), isNotEmpty);

      final homeButton = find.byType(HomeHoldButton);
      expect(homeButton, findsOneWidget);
      final topLeft = tester.getTopLeft(homeButton);
      expect(topLeft.dx, equals(16.0));
      expect(topLeft.dy, equals(16.0));
    },
  );
}
