import 'package:flame/components.dart' show ParticleSystemComponent;
import 'package:flame/effects.dart';
import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:playbox/flame/fire_station_backdrop.dart';
import 'package:playbox/flame/fire_station_game.dart';
import 'package:playbox/ports/audio_port.dart';
import 'package:playbox/ports/clock.dart';
import 'package:playbox/ports/settings_store.dart';
import 'package:playbox/ui/fire_station_stage.dart';
import 'package:playbox/ui/home_hold_button.dart';
import 'package:playbox/ui/playbox_app.dart';

import '../helpers/storybook_fade.dart';

class _FakeAudioPort implements AudioPort {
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

Future<void> _holdAndAdvance(
  WidgetTester tester,
  _FakeClock clock,
  Finder target,
  Duration duration,
) async {
  final gesture = await tester.startGesture(tester.getCenter(target));
  await tester.pump();
  clock.advance(duration);
  await tester.pump(const Duration(milliseconds: 16));
  await gesture.up();
  await tester.pump();
}

Future<FireStationGame> _enterFireStation(
  WidgetTester tester, {
  required _FakeAudioPort audio,
  required _FakeClock clock,
  SettingsStore? settings,
  Size surfaceSize = const Size(1366, 1024),
}) async {
  await tester.binding.setSurfaceSize(surfaceSize);
  addTearDown(() => tester.binding.setSurfaceSize(null));

  await tester.pumpWidget(
    PlayboxApp(
      audio: audio,
      clock: clock,
      settings: settings ?? InMemorySettingsStore(),
    ),
  );
  await tester.pump();

  await tester.tap(find.bySemanticsLabel('Fire Station'));
  await tester.pump();
  await tester.pump();
  await pumpStorybookFade(tester);
  await tester.pump(const Duration(milliseconds: 50));

  return tester
      .widget<GameWidget<FireStationGame>>(
        find.byType(GameWidget<FireStationGame>),
      )
      .game!;
}

void main() {
  testWidgets(
    'entering Fire Station shows simplified stage with backdrop, Fire Truck, 2-3 fires, bundled sprites, and zero v1 sandbox clutter',
    (tester) async {
      final audio = _FakeAudioPort();
      final clock = _FakeClock(DateTime(2026, 12, 7, 10, 0));

      final game = await _enterFireStation(
        tester,
        audio: audio,
        clock: clock,
      );

      expect(find.byType(FireStationStage), findsOneWidget);
      expect(find.byType(GameWidget<FireStationGame>), findsOneWidget);
      expect(find.byType(HomeHoldButton), findsOneWidget);

      expect(
        game.world.children.whereType<FireStationBackdrop>(),
        hasLength(1),
      );
      expect(
        game.world.children.whereType<FireTruckComponent>(),
        hasLength(1),
      );
      expect(
        game.world.children.whereType<FireSlotComponent>(),
        hasLength(6),
      );
      expect(game.controller.activeFires.length, inInclusiveRange(2, 3));

      await tester.runAsync(() => game.preloadSprites());
      await tester.pump();

      final truck = game.world.children.whereType<FireTruckComponent>().single;
      expect(truck.hasSprite, isTrue);
      for (final slot in game.world.children.whereType<FireSlotComponent>()) {
        expect(slot.hasSprite, isTrue);
      }
    },
  );

  testWidgets(
    'tapping fire extinguishes with particles and waterSpray, empty space splashes, and Fire Truck tap bounces with siren',
    (tester) async {
      final audio = _FakeAudioPort();
      final clock = _FakeClock(DateTime(2026, 12, 7, 10, 0));
      final game = await _enterFireStation(
        tester,
        audio: audio,
        clock: clock,
      );
      audio.played.clear();

      final fire = game.controller.activeFires.first;
      await tester.tapAt(fire.position + const Offset(100, 0));
      await tester.pump(const Duration(milliseconds: 50));

      expect(game.controller.isSlotActive(fire.slotIndex), isFalse);
      expect(game.controller.waveExtinguishedCount, equals(1));
      expect(audio.played.last.cue, equals(SoundCue.waterSpray));
      expect(
        game.world.children.whereType<ParticleSystemComponent>(),
        isNotEmpty,
      );

      audio.played.clear();
      await tester.tapAt(const Offset(900, 175));
      await tester.pump(const Duration(milliseconds: 50));
      expect(audio.played.length, equals(1));
      expect(audio.played.first.cue, equals(SoundCue.waterSpray));

      audio.played.clear();
      await tester.tapAt(game.controller.truckPosition);
      await tester.pump(const Duration(milliseconds: 50));
      expect(game.controller.isTruckReacting, isTrue);
      expect(audio.played.last.cue, equals(SoundCue.fireTruckSiren));
      expect(audio.played.last.intensity, equals(SoundIntensity.loudAlert));
      final truck = game.world.children.whereType<FireTruckComponent>().single;
      expect(truck.children.whereType<ScaleEffect>(), isNotEmpty);
    },
  );

  testWidgets(
    'Quiet Mode mutes Fire Truck siren on tap while keeping bounce feedback and waterSpray audio',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1366, 1024));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final audio = _FakeAudioPort();
      final clock = _FakeClock(DateTime(2026, 12, 7, 10, 0));

      await tester.pumpWidget(
        PlayboxApp(
          audio: audio,
          clock: clock,
          settings: InMemorySettingsStore(),
        ),
      );
      await tester.pump();

      await _holdAndAdvance(
        tester,
        clock,
        find.bySemanticsLabel('Parent Gate'),
        const Duration(seconds: 3),
      );
      expect(find.text('Parent Corner'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('quietModeSwitch')));
      await tester.pump();
      await tester.tap(find.byTooltip('Close Parent Corner'));
      await tester.pump();

      await tester.tap(find.bySemanticsLabel('Fire Station'));
      await tester.pump();
      await tester.pump();
      await pumpStorybookFade(tester);
      await tester.pump(const Duration(milliseconds: 50));
      expect(audio.played, isEmpty);

      final game = tester
          .widget<GameWidget<FireStationGame>>(
            find.byType(GameWidget<FireStationGame>),
          )
          .game!;
      expect(game.controller.isQuietMode, isTrue);

      await tester.tapAt(game.controller.truckPosition);
      await tester.pump(const Duration(milliseconds: 50));

      expect(game.controller.isTruckReacting, isTrue);
      final truck = game.world.children.whereType<FireTruckComponent>().single;
      expect(truck.children.whereType<ScaleEffect>(), isNotEmpty);
      expect(
        audio.played.where((e) => e.cue == SoundCue.fireTruckSiren),
        isEmpty,
      );

      final fire = game.controller.activeFires.first;
      await tester.tapAt(fire.position);
      await tester.pump(const Duration(milliseconds: 50));
      expect(game.controller.isSlotActive(fire.slotIndex), isFalse);
      expect(audio.played.last.cue, equals(SoundCue.waterSpray));

      audio.played.clear();
      await tester.tapAt(const Offset(900, 175));
      await tester.pump(const Duration(milliseconds: 50));
      expect(audio.played.single.cue, equals(SoundCue.waterSpray));
    },
  );

  testWidgets(
    'dragging sweeps fires continuously with rate-limited audio and 5th extinguish runs wave celebration',
    (tester) async {
      final audio = _FakeAudioPort();
      final clock = _FakeClock(DateTime(2026, 12, 7, 10, 0));
      final game = await _enterFireStation(
        tester,
        audio: audio,
        clock: clock,
      );
      audio.played.clear();

      final initialFires = game.controller.activeFires.toList();
      final drag = await tester.startGesture(const Offset(600, 220));
      await tester.pump(const Duration(milliseconds: 20));
      clock.advance(const Duration(milliseconds: 100));
      await drag.moveTo(initialFires[0].position);
      await tester.pump(const Duration(milliseconds: 20));
      clock.advance(const Duration(milliseconds: 260));
      await drag.moveTo(initialFires[1].position);
      await tester.pump(const Duration(milliseconds: 20));
      await drag.up();
      await tester.pump(const Duration(milliseconds: 20));

      expect(game.controller.isSlotActive(initialFires[0].slotIndex), isFalse);
      expect(game.controller.isSlotActive(initialFires[1].slotIndex), isFalse);
      expect(
        audio.played.where((e) => e.cue == SoundCue.waterSpray).length,
        equals(2),
      );

      while (game.controller.waveExtinguishedCount < 5) {
        if (game.controller.activeFires.isEmpty) {
          clock.advance(const Duration(seconds: 1));
          await tester.pump(const Duration(milliseconds: 50));
        }
        final nextFire = game.controller.activeFires.first;
        await tester.tapAt(nextFire.position);
        await tester.pump(const Duration(milliseconds: 50));
        if (!game.controller.isCelebrating) {
          clock.advance(const Duration(seconds: 1));
          await tester.pump(const Duration(milliseconds: 50));
        }
      }

      expect(game.controller.isCelebrating, isTrue);
      expect(game.controller.activeFires, isEmpty);

      clock.advance(const Duration(milliseconds: 1300));
      await tester.pump(const Duration(milliseconds: 50));

      expect(game.controller.isCelebrating, isFalse);
      expect(game.controller.waveExtinguishedCount, equals(0));
      expect(game.controller.activeFires.length, inInclusiveRange(2, 3));
    },
  );

  testWidgets(
    'resting palm elsewhere on canvas does not block tapping or sweeping fires, and 0.8s Home hold exits cleanly',
    (tester) async {
      final audio = _FakeAudioPort();
      final clock = _FakeClock(DateTime(2026, 12, 7, 10, 0));
      final game = await _enterFireStation(
        tester,
        audio: audio,
        clock: clock,
      );

      final palm = await tester.startGesture(const Offset(900, 180));
      await tester.pump(const Duration(milliseconds: 20));
      await palm.moveBy(const Offset(10, 6));
      await tester.pump(const Duration(milliseconds: 20));

      final fires = game.controller.activeFires.toList();
      final tapFinger = await tester.startGesture(fires[0].position);
      await tester.pump(const Duration(milliseconds: 20));
      await tapFinger.moveTo(fires[1].position);
      await tester.pump(const Duration(milliseconds: 20));
      await tapFinger.up();
      await palm.up();
      await tester.pump(const Duration(milliseconds: 20));

      expect(game.controller.isSlotActive(fires[0].slotIndex), isFalse);
      expect(game.controller.isSlotActive(fires[1].slotIndex), isFalse);

      await _holdAndAdvance(
        tester,
        clock,
        find.byType(HomeHoldButton),
        const Duration(milliseconds: 800),
      );
      await pumpStorybookFade(tester);
      expect(find.byType(FireStationStage), findsNothing);
      expect(find.bySemanticsLabel('Fire Station'), findsOneWidget);
    },
  );

  testWidgets(
    'Wind-Down hides fires, dims sky, plays alternating yawns/chimes with Zzz, and Wake Up restores fires',
    (tester) async {
      final audio = _FakeAudioPort();
      final clock = _FakeClock(DateTime(2026, 12, 7, 19, 30));
      final game = await _enterFireStation(
        tester,
        audio: audio,
        clock: clock,
      );
      audio.played.clear();

      await _holdAndAdvance(
        tester,
        clock,
        find.bySemanticsLabel('Parent Gate'),
        const Duration(seconds: 3),
      );
      await tester.tap(find.text('Sleep Now'));
      await tester.pump();
      await tester.tap(find.byTooltip('Close Parent Corner'));
      await tester.pump();

      expect(game.controller.isSleeping, isTrue);
      expect(game.controller.activeFires, isEmpty);
      expect(game.backgroundColor(), equals(FireStationGame.nightSkyColor));

      await tester.tapAt(const Offset(683, 512));
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tapAt(game.controller.truckPosition);
      await tester.pump(const Duration(milliseconds: 50));

      expect(
        audio.played.map((e) => e.cue),
        equals([SoundCue.windDownYawn, SoundCue.windDownChime]),
      );
      expect(
        game.world.children.whereType<ParticleSystemComponent>(),
        isNotEmpty,
      );

      await _holdAndAdvance(
        tester,
        clock,
        find.bySemanticsLabel('Parent Gate'),
        const Duration(seconds: 3),
      );
      await tester.tap(find.text('Wake Up'));
      await tester.pump();
      await tester.tap(find.byTooltip('Close Parent Corner'));
      await tester.pump();

      expect(game.controller.isSleeping, isFalse);
      expect(game.controller.activeFires.length, inInclusiveRange(2, 3));
    },
  );

  testWidgets(
    'compact landscape viewport converts coordinates cleanly so tapping a fire extinguishes it without overflow',
    (tester) async {
      final audio = _FakeAudioPort();
      final clock = _FakeClock(DateTime(2026, 12, 7, 10, 0));
      final game = await _enterFireStation(
        tester,
        audio: audio,
        clock: clock,
        surfaceSize: const Size(667, 375),
      );

      expect(tester.takeException(), isNull);
      final fire = game.controller.activeFires.first;
      final screenPoint = game.camera.localToGlobal(
        Vector2(fire.position.dx, fire.position.dy),
      );
      await tester.tapAt(Offset(screenPoint.x, screenPoint.y));
      await tester.pump(const Duration(milliseconds: 50));

      expect(game.controller.isSlotActive(fire.slotIndex), isFalse);
      expect(game.controller.waveExtinguishedCount, equals(1));
    },
  );
}
