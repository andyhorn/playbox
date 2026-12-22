import 'dart:math' as math;

import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:playbox/controllers/dig_site_controller.dart';
import 'package:playbox/controllers/parent_settings_controller.dart';
import 'package:playbox/flame/cover_stage_camera.dart';
import 'package:playbox/flame/dig_site_backdrop.dart';
import 'package:playbox/flame/dig_site_game.dart';
import 'package:playbox/ports/audio_port.dart';
import 'package:playbox/ports/clock.dart';
import 'package:playbox/ports/rive_actor_contracts.dart';
import 'package:playbox/ports/settings_store.dart';
import 'package:playbox/ui/dig_site_stage.dart';
import 'package:playbox/worlds/world_definition.dart';

class _FakeAudioPort implements AudioPort {
  final List<SoundCue> played = [];

  @override
  void play(
    SoundCue cue, {
    SoundIntensity intensity = SoundIntensity.standard,
    double volume = 1.0,
  }) {
    played.add(cue);
  }
}

class _FakeClock implements Clock {
  final DateTime _now = DateTime(2026, 12, 22, 10, 0);

  @override
  DateTime now() => _now;
}

Future<DigSiteGame> _pumpDigSiteStage(
  WidgetTester tester, {
  Size surfaceSize = const Size(1366, 1024),
  _FakeAudioPort? audio,
  ParentSettingsController? settings,
  int seed = 1,
}) async {
  await tester.binding.setSurfaceSize(surfaceSize);
  addTearDown(() => tester.binding.setSurfaceSize(null));

  final parentSettings =
      settings ??
      ParentSettingsController(
        settings: InMemorySettingsStore(),
        clock: _FakeClock(),
      );
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: DigSiteStage(
          world: WorldRegistry.allWorlds.firstWhere(
            (w) => w.id == WorldId.digSite,
          ),
          clock: _FakeClock(),
          parentSettings: parentSettings,
          audio: audio ?? _FakeAudioPort(),
          random: math.Random(seed),
        ),
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));

  final game = tester
      .widget<GameWidget<DigSiteGame>>(find.byType(GameWidget<DigSiteGame>))
      .game!;
  await tester.runAsync(() => game.preloadSprites());
  await tester.pump();
  return game;
}

void main() {
  testWidgets('renders Dump Truck Dig Site with zero Text widgets', (
    tester,
  ) async {
    final game = await _pumpDigSiteStage(tester);

    expect(find.byType(Text), findsNothing);
    expect(game.world.children.whereType<DigSiteBackdrop>(), isNotEmpty);
    expect(game.truckSlot.contract, equals(RiveActorContracts.dumpTruck));
    expect(game.controller.phase, equals(DigLoadPhase.filling));
  });

  testWidgets('fills wide iPad screen edge to edge using cover camera zoom', (
    tester,
  ) async {
    const wideSize = Size(1210, 834);
    final game = await _pumpDigSiteStage(tester, surfaceSize: wideSize);

    expect(game.camera.viewfinder.zoom, closeTo(coverStageZoom(wideSize), 1e-4));
  });

  testWidgets('syncs boulders onto the Flame stage and responds to taps', (
    tester,
  ) async {
    final audio = _FakeAudioPort();
    final game = await _pumpDigSiteStage(tester, audio: audio, seed: 2);

    for (var i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(game.boulderComponents, isNotEmpty);
    expect(
      game.truckSlot.fallback.position,
      equals(game.truckSlot.size / 2),
    );

    final truckRect = game.controller.truckBodyRect;
    await tester.tapAt(Offset(truckRect.center.dx, truckRect.top + 30));
    await tester.pump(const Duration(milliseconds: 50));
    expect(audio.played, contains(SoundCue.trafficConeBeep));
  });

  testWidgets('Wind-Down clears boulder components and switches to night sky', (
    tester,
  ) async {
    final settings = ParentSettingsController(
      settings: InMemorySettingsStore(),
      clock: _FakeClock(),
    );
    final game = await _pumpDigSiteStage(tester, settings: settings, seed: 3);

    for (var i = 0; i < 30; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(game.boulderComponents, isNotEmpty);
    expect(
      game.truckSlot.fallback.position,
      equals(game.truckSlot.size / 2),
    );

    settings.triggerWindDownNow();
    await tester.pump(const Duration(milliseconds: 50));
    expect(game.boulderComponents, isEmpty);
    expect(game.backgroundColor(), equals(DigSiteGame.nightSkyColor));
  });
}
