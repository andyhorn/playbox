import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:playbox/controllers/parent_settings_controller.dart';
import 'package:playbox/flame/airplane_sky_backdrop.dart';
import 'package:playbox/flame/airplane_sky_game.dart';
import 'package:playbox/flame/airplane_toy.dart';
import 'package:playbox/flame/color_sort_game.dart';
import 'package:playbox/flame/dig_site_backdrop.dart';
import 'package:playbox/flame/dig_site_game.dart';
import 'package:playbox/flame/fire_alarm_backdrops.dart';
import 'package:playbox/flame/fire_alarm_game.dart';
import 'package:playbox/flame/fire_alarm_truck_component.dart';
import 'package:playbox/flame/fire_pin_component.dart';
import 'package:playbox/flame/move_and_go_game.dart';
import 'package:playbox/flame/rive_actor_slot.dart';
import 'package:playbox/flame/shape_sorter_game.dart';
import 'package:playbox/ports/audio_port.dart';
import 'package:playbox/ports/clock.dart';
import 'package:playbox/ports/settings_store.dart';
import 'package:playbox/ui/airplane_sky_stage.dart';
import 'package:playbox/ui/bug_garden_stage.dart';
import 'package:playbox/ui/color_sort_stage.dart';
import 'package:playbox/ui/dig_site_stage.dart';
import 'package:playbox/ui/fire_alarm_stage.dart';
import 'package:playbox/ui/home_button.dart';
import 'package:playbox/ui/move_and_go_stage.dart';
import 'package:playbox/ui/ocean_reef_stage.dart';
import 'package:playbox/ui/paper_grain_overlay.dart';
import 'package:playbox/ui/shape_sorter_stage.dart';
import 'package:playbox/ui/slime_lab_stage.dart';
import 'package:playbox/ui/train_yard_stage.dart';
import 'package:playbox/ui/world_stage_view.dart';
import 'package:playbox/worlds/world_definition.dart';

class _RecordingAudioPort implements AudioPort {
  final List<({SoundCue cue, SoundIntensity intensity, double volume})> played =
      [];

  @override
  void play(
    SoundCue cue, {
    SoundIntensity intensity = SoundIntensity.standard,
    double volume = 1.0,
  }) {
    played.add((cue: cue, intensity: intensity, volume: volume));
  }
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

class _TestStageShell extends StatelessWidget {
  const _TestStageShell({
    super.key,
    required this.worldId,
    required this.clock,
    required this.parentSettings,
    required this.onReturnHome,
  });

  final WorldId worldId;
  final Clock clock;
  final ParentSettingsController parentSettings;
  final VoidCallback onReturnHome;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      home: WorldStageView(
        world: WorldRegistry.byId(worldId),
        clock: clock,
        parentSettings: parentSettings,
        audio: const SilentAudioPort(),
        onReturnHome: onReturnHome,
      ),
    );
  }
}

void main() {
  testWidgets(
    'WorldStageView routes Fire Station directly to FireAlarmStage with top-left HomeButton',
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
            parentSettings: parentSettings,
            audio: const SilentAudioPort(),
            onReturnHome: () => returnedHome = true,
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(find.byType(FireAlarmStage), findsOneWidget);
      expect(find.byType(DigSiteStage), findsNothing);

      final game = tester
          .widget<GameWidget<FireAlarmGame>>(
            find.byType(GameWidget<FireAlarmGame>),
          )
          .game!;
      expect(game.world.children.whereType<FireMapBackdrop>(), hasLength(1));
      expect(game.world.children.whereType<FireSceneBackdrop>(), hasLength(3));
      final truckSlots = game.world.children
          .whereType<RiveActorSlot<FireAlarmTruckComponent>>();
      expect(truckSlots, hasLength(1));
      expect(truckSlots.single.fallback, isA<FireAlarmTruckComponent>());
      expect(game.world.children.whereType<FirePinComponent>(), hasLength(3));

      final homeButton = find.byType(HomeButton);
      expect(homeButton, findsOneWidget);
      final topLeft = tester.getTopLeft(homeButton);
      expect(topLeft.dx, equals(16.0));
      expect(topLeft.dy, equals(16.0));

      // First tap arms without exiting; second tap confirms return home.
      await tester.tap(homeButton);
      await tester.pump();
      expect(returnedHome, isFalse);

      await tester.tap(homeButton);
      await tester.pump();

      expect(returnedHome, isTrue);
    },
  );

  testWidgets(
    'WorldStageView routes Dig Site directly to DigSiteStage and swaps cleanly when WorldId changes',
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
          parentSettings: parentSettings,
          onReturnHome: () {},
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.byType(FireAlarmStage), findsOneWidget);
      expect(find.byType(DigSiteStage), findsNothing);

      await tester.pumpWidget(
        _TestStageShell(
          worldId: WorldId.digSite,
          clock: clock,
          parentSettings: parentSettings,
          onReturnHome: () {},
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(find.byType(FireAlarmStage), findsNothing);
      expect(find.byType(DigSiteStage), findsOneWidget);

      final game = tester
          .widget<GameWidget<DigSiteGame>>(find.byType(GameWidget<DigSiteGame>))
          .game!;
      expect(game.controller.viewportSize, equals(const Size(1366, 1024)));
      expect(game.world.children.whereType<DigSiteBackdrop>(), isNotEmpty);

      final homeButton = find.byType(HomeButton);
      expect(homeButton, findsOneWidget);
      final topLeft = tester.getTopLeft(homeButton);
      expect(topLeft.dx, equals(16.0));
      expect(topLeft.dy, equals(16.0));
    },
  );

  testWidgets(
    'WorldStageView routes Phase 2 destinations directly to full Flame stages with HomeButton and Wind-Down support',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1366, 1024));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final destinations = [
        (WorldId.airplaneSky, AirplaneSkyStage),
        (WorldId.shapeSorter, ShapeSorterStage),
        (WorldId.moveAndGo, MoveAndGoStage),
        (WorldId.colorSort, ColorSortStage),
      ];

      expect(
        WorldId.values,
        equals(const [
          WorldId.fireStation,
          WorldId.digSite,
          WorldId.airplaneSky,
          WorldId.oceanReef,
          WorldId.slimeLab,
          WorldId.trainYard,
          WorldId.bugGarden,
          WorldId.shapeSorter,
          WorldId.moveAndGo,
          WorldId.colorSort,
        ]),
      );

      for (final (worldId, stageType) in destinations) {
        final clock = _FakeClock(DateTime(2026, 12, 7, 19, 30));
        final audio = _RecordingAudioPort();
        final parentSettings = ParentSettingsController(
          settings: InMemorySettingsStore(),
          clock: clock,
        );
        addTearDown(parentSettings.dispose);

        var returnedHome = false;
        await tester.pumpWidget(
          MaterialApp(
            key: ValueKey('app-${worldId.name}'),
            home: WorldStageView(
              world: WorldRegistry.byId(worldId),
              clock: clock,
              parentSettings: parentSettings,
              audio: audio,
              onReturnHome: () => returnedHome = true,
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));
        await tester.pump(const Duration(milliseconds: 16));

        expect(find.byType(stageType), findsOneWidget);
        expect(find.byKey(ValueKey(worldId)), findsOneWidget);
        expect(find.byType(Text), findsNothing);

        switch (worldId) {
          case WorldId.airplaneSky:
            final game = tester
                .widget<GameWidget<AirplaneSkyGame>>(
                  find.byType(GameWidget<AirplaneSkyGame>),
                )
                .game!;
            expect(
              game.world.children.whereType<AirplaneSkyBackdrop>(),
              hasLength(1),
            );
            expect(
              game.world.children
                  .whereType<RiveActorSlot<AirplaneToyComponent>>(),
              hasLength(1),
            );
            expect(game.airplaneSlot.fallback.isMounted, isTrue);
            expect(
              game.world.children.whereType<SkyTargetsLayer>(),
              hasLength(1),
            );
          case WorldId.shapeSorter:
            final game = tester
                .widget<GameWidget<ShapeSorterGame>>(
                  find.byType(GameWidget<ShapeSorterGame>),
                )
                .game!;
            expect(
              game.world.children.whereType<ShapeSorterBoardComponent>(),
              hasLength(1),
            );
            expect(
              game.world.children.whereType<ShapeCutoutComponent>(),
              hasLength(3),
            );
            expect(
              game.world.children.whereType<ShapePieceComponent>(),
              hasLength(3),
            );
          case WorldId.moveAndGo:
            final game = tester
                .widget<GameWidget<MoveAndGoGame>>(
                  find.byType(GameWidget<MoveAndGoGame>),
                )
                .game!;
            expect(
              game.world.children.whereType<AdventurePathBackdrop>(),
              hasLength(1),
            );
            expect(
              game.world.children
                  .whereType<RiveActorSlot<TrailRunnerComponent>>(),
              hasLength(1),
            );
            expect(
              game.world.children.whereType<MoveAndGoObstacleComponent>(),
              hasLength(1),
            );
            expect(find.byType(DirectionalArrowButton), findsOneWidget);
          case WorldId.colorSort:
            final game = tester
                .widget<GameWidget<ColorSortGame>>(
                  find.byType(GameWidget<ColorSortGame>),
                )
                .game!;
            expect(
              game.world.children.whereType<ColorSortPlaymatComponent>(),
              hasLength(1),
            );
            expect(
              game.world.children.whereType<ColorSortBinComponent>(),
              hasLength(3),
            );
            expect(
              game.world.children.whereType<ColorSortPieceComponent>(),
              hasLength(9),
            );
          case WorldId.fireStation:
          case WorldId.digSite:
          case WorldId.oceanReef:
          case WorldId.slimeLab:
          case WorldId.trainYard:
          case WorldId.bugGarden:
            fail('Unexpected Phase 1 world in Phase 2 loop: $worldId');
        }

        final homeButton = find.byType(HomeButton);
        expect(homeButton, findsOneWidget);
        expect(tester.getTopLeft(homeButton), equals(const Offset(16.0, 16.0)));

        parentSettings.triggerWindDownNow();
        await tester.pump();
        if (worldId == WorldId.moveAndGo) {
          expect(find.byType(DirectionalArrowButton), findsNothing);
        }

        await tester.tapAt(const Offset(683, 512));
        await tester.pump();
        await tester.tapAt(const Offset(683, 512));
        await tester.pump();
        expect(
          audio.played.map((e) => e.cue),
          equals([SoundCue.windDownYawn, SoundCue.windDownChime]),
        );

        await tester.tap(homeButton);
        await tester.pump();
        expect(returnedHome, isFalse);

        await tester.tap(homeButton);
        await tester.pump();

        expect(returnedHome, isTrue);
      }
    },
  );

  testWidgets(
    'each sandbox stage draws exactly one PaperGrainOverlay covering the stage',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1366, 1024));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final sandboxStages = [
        (WorldId.fireStation, FireAlarmStage),
        (WorldId.digSite, DigSiteStage),
        (WorldId.airplaneSky, AirplaneSkyStage),
        (WorldId.oceanReef, OceanReefStage),
        (WorldId.slimeLab, SlimeLabStage),
        (WorldId.trainYard, TrainYardStage),
        (WorldId.bugGarden, BugGardenStage),
      ];

      for (final (worldId, stageType) in sandboxStages) {
        final clock = _FakeClock(DateTime(2026, 12, 7, 9, 0));
        final parentSettings = ParentSettingsController(
          settings: InMemorySettingsStore(),
          clock: clock,
        );
        addTearDown(parentSettings.dispose);

        await tester.pumpWidget(
          _TestStageShell(
            key: ValueKey('grain-${worldId.name}'),
            worldId: worldId,
            clock: clock,
            parentSettings: parentSettings,
            onReturnHome: () {},
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));

        expect(find.byType(stageType), findsOneWidget);
        expect(find.byType(PaperGrainOverlay), findsOneWidget);
        expect(
          tester.getSize(find.byType(PaperGrainOverlay)),
          equals(tester.getSize(find.byType(stageType))),
        );
      }
    },
  );
}
