import 'package:flame/components.dart' show ParticleSystemComponent;
import 'package:flame/effects.dart';
import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:playbox/flame/dig_site_backdrop.dart';
import 'package:playbox/flame/fire_station_game.dart';
import 'package:playbox/flame/hotspot_component.dart';
import 'package:playbox/flame/playbox_world_game.dart';
import 'package:playbox/flame/toy_component.dart';
import 'package:playbox/ports/audio_port.dart';
import 'package:playbox/ports/clock.dart';
import 'package:playbox/ports/settings_store.dart';
import 'package:playbox/ui/home_hold_button.dart';
import 'package:playbox/ui/playbox_app.dart';
import 'package:playbox/worlds/sandbox_definition.dart';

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

void main() {
  Widget buildTestApp({
    Key? key,
    required AudioPort audio,
    required Clock clock,
    SettingsStore? settings,
  }) {
    return PlayboxApp(
      key: key,
      audio: audio,
      clock: clock,
      settings: settings ?? InMemorySettingsStore(),
    );
  }

  testWidgets('launches straight into icon-only Home Hub with both Worlds', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1366, 1024));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final audio = _FakeAudioPort();
    final clock = _FakeClock(DateTime(2026, 12, 6, 9, 0));

    await tester.pumpWidget(buildTestApp(audio: audio, clock: clock));
    await tester.pump();

    expect(find.bySemanticsLabel('Fire Station'), findsOneWidget);
    expect(find.bySemanticsLabel('Dig Site'), findsOneWidget);
    expect(find.byType(Text), findsNothing);
    expect(find.byType(GameWidget<PlayboxWorldGame>), findsNothing);
  });

  testWidgets('tapping a World card plays sound and opens Flame World stage', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1366, 1024));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final audio = _FakeAudioPort();
    final clock = _FakeClock(DateTime(2026, 12, 6, 9, 0));

    await tester.pumpWidget(buildTestApp(audio: audio, clock: clock));
    await tester.pump();

    await tester.tap(find.bySemanticsLabel('Dig Site'));
    await tester.pump();
    await tester.pump();

    expect(audio.played.length, equals(1));
    expect(audio.played.first.cue, equals(SoundCue.digSiteEntry));
    expect(find.byType(GameWidget<PlayboxWorldGame>), findsOneWidget);
    expect(find.bySemanticsLabel('Home'), findsOneWidget);

    final gameWidget = tester.widget<GameWidget<PlayboxWorldGame>>(
      find.byType(GameWidget<PlayboxWorldGame>),
    );
    final game = gameWidget.game!;
    expect(game.controller.viewportSize, equals(const Size(1366, 1024)));
  });

  testWidgets(
    'holding top-left Home button for 0.8s returns to Home Hub; early release cancels',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1366, 1024));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final audio = _FakeAudioPort();
      final clock = _FakeClock(DateTime(2026, 12, 6, 9, 0));

      await tester.pumpWidget(buildTestApp(audio: audio, clock: clock));
      await tester.pump();

      await tester.tap(find.bySemanticsLabel('Fire Station'));
      await tester.pump();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      final homeButtonFinder = find.byType(HomeHoldButton);
      expect(homeButtonFinder, findsOneWidget);

      final topLeft = tester.getTopLeft(homeButtonFinder);
      expect(topLeft.dx, lessThan(100));
      expect(topLeft.dy, lessThan(100));

      final shortGesture = await tester.startGesture(
        tester.getCenter(homeButtonFinder),
      );
      await tester.pump();
      clock.advance(const Duration(milliseconds: 400));
      await tester.pump(const Duration(milliseconds: 16));

      final progressIndicator = tester.widget<CircularProgressIndicator>(
        find.descendant(
          of: homeButtonFinder,
          matching: find.byType(CircularProgressIndicator),
        ),
      );
      expect(progressIndicator.value, closeTo(0.5, 0.05));

      await shortGesture.up();
      await tester.pump();
      expect(find.byType(GameWidget<FireStationGame>), findsOneWidget);

      await _holdAndAdvance(
        tester,
        clock,
        homeButtonFinder,
        const Duration(milliseconds: 800),
      );

      expect(find.byType(GameWidget<FireStationGame>), findsNothing);
      expect(find.bySemanticsLabel('Fire Station'), findsOneWidget);
      expect(find.bySemanticsLabel('Dig Site'), findsOneWidget);
    },
  );

  testWidgets(
    'secondary pointer on Home button does not reset or cancel active hold',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1366, 1024));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final audio = _FakeAudioPort();
      final clock = _FakeClock(DateTime(2026, 12, 6, 9, 0));

      await tester.pumpWidget(buildTestApp(audio: audio, clock: clock));
      await tester.pump();

      await tester.tap(find.bySemanticsLabel('Fire Station'));
      await tester.pump();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      final homeButtonFinder = find.byType(HomeHoldButton);
      final center = tester.getCenter(homeButtonFinder);

      final firstFinger = await tester.startGesture(center);
      await tester.pump();
      clock.advance(const Duration(milliseconds: 400));
      await tester.pump(const Duration(milliseconds: 16));

      final secondFinger = await tester.startGesture(center);
      await tester.pump();
      await secondFinger.up();
      await tester.pump();

      clock.advance(const Duration(milliseconds: 400));
      await tester.pump(const Duration(milliseconds: 16));
      await firstFinger.up();
      await tester.pump();

      expect(find.byType(GameWidget<FireStationGame>), findsNothing);
      expect(find.bySemanticsLabel('Fire Station'), findsOneWidget);
    },
  );

  testWidgets('Home Hub lays out without overflow on compact landscape size', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(667, 375));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final audio = _FakeAudioPort();
    final clock = _FakeClock(DateTime(2026, 12, 6, 9, 0));

    await tester.pumpWidget(buildTestApp(audio: audio, clock: clock));
    await tester.pump();

    expect(tester.takeException(), isNull);
    expect(find.bySemanticsLabel('Fire Station'), findsOneWidget);
    expect(find.bySemanticsLabel('Dig Site'), findsOneWidget);
  });

  testWidgets(
    'Parent Gate requires continuous 3.0s hold to open Parent Corner; early release cancels',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1366, 1024));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final audio = _FakeAudioPort();
      final clock = _FakeClock(DateTime(2026, 12, 6, 19, 0));

      await tester.pumpWidget(buildTestApp(audio: audio, clock: clock));
      await tester.pump();

      final gateFinder = find.bySemanticsLabel('Parent Gate');
      expect(gateFinder, findsOneWidget);
      expect(tester.getTopRight(gateFinder).dx, greaterThan(1200));
      expect(tester.getTopRight(gateFinder).dy, lessThan(120));

      await _holdAndAdvance(
        tester,
        clock,
        gateFinder,
        const Duration(seconds: 2),
      );
      expect(find.text('Parent Corner'), findsNothing);

      await _holdAndAdvance(
        tester,
        clock,
        gateFinder,
        const Duration(seconds: 3),
      );
      expect(find.text('Parent Corner'), findsOneWidget);
    },
  );

  testWidgets(
    'Parent Corner Master Volume and Quiet Mode filter World entry audio',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1366, 1024));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final audio = _FakeAudioPort();
      final clock = _FakeClock(DateTime(2026, 12, 6, 19, 0));
      final store = InMemorySettingsStore();

      await tester.pumpWidget(
        buildTestApp(audio: audio, clock: clock, settings: store),
      );
      await tester.pump();

      await _holdAndAdvance(
        tester,
        clock,
        find.bySemanticsLabel('Parent Gate'),
        const Duration(seconds: 3),
      );
      expect(find.text('Parent Corner'), findsOneWidget);

      final sliderFinder = find.byType(Slider);
      expect(sliderFinder, findsOneWidget);
      final sliderRect = tester.getRect(sliderFinder);
      await tester.tapAt(
        Offset(sliderRect.left + sliderRect.width * 0.25, sliderRect.center.dy),
      );
      await tester.pump();

      await tester.tap(find.byType(Switch));
      await tester.pump();

      await tester.tap(find.byTooltip('Close Parent Corner'));
      await tester.pump();
      expect(find.text('Parent Corner'), findsNothing);

      await tester.tap(find.bySemanticsLabel('Fire Station'));
      await tester.pump();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(audio.played, isEmpty);

      await _holdAndAdvance(
        tester,
        clock,
        find.byType(HomeHoldButton),
        const Duration(milliseconds: 800),
      );

      await tester.tap(find.bySemanticsLabel('Dig Site'));
      await tester.pump();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(audio.played.length, equals(1));
      expect(audio.played.first.cue, equals(SoundCue.digSiteEntry));
      expect(audio.played.first.volume, lessThan(0.5));
    },
  );

  testWidgets(
    'Wind-Down timer and Sleep Now dim active World to night, play yawns/chimes on tap, and Wake Up restores play',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1366, 1024));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final audio = _FakeAudioPort();
      final clock = _FakeClock(DateTime(2026, 12, 6, 19, 30));
      final store = InMemorySettingsStore();

      await tester.pumpWidget(
        buildTestApp(audio: audio, clock: clock, settings: store),
      );
      await tester.pump();

      await tester.tap(find.bySemanticsLabel('Fire Station'));
      await tester.pump();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      audio.played.clear();

      final gameWidget = tester.widget<GameWidget<FireStationGame>>(
        find.byType(GameWidget<FireStationGame>),
      );
      final game = gameWidget.game!;
      expect(game.controller.isSleeping, isFalse);

      await _holdAndAdvance(
        tester,
        clock,
        find.bySemanticsLabel('Parent Gate'),
        const Duration(seconds: 3),
      );

      await tester.tap(find.text('10 min'));
      await tester.pump();
      expect(find.textContaining('Wind-Down in'), findsOneWidget);

      await tester.tap(find.byTooltip('Close Parent Corner'));
      await tester.pump();

      clock.advance(const Duration(minutes: 10));
      await tester.pump(const Duration(seconds: 1));
      await tester.pump();

      expect(game.controller.isSleeping, isTrue);
      expect(game.backgroundColor(), equals(FireStationGame.nightSkyColor));

      await tester.tapAt(const Offset(683, 512));
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tapAt(const Offset(683, 512));
      await tester.pump(const Duration(milliseconds: 50));

      expect(
        audio.played.map((e) => e.cue),
        equals([SoundCue.windDownYawn, SoundCue.windDownChime]),
      );

      await _holdAndAdvance(
        tester,
        clock,
        find.bySemanticsLabel('Parent Gate'),
        const Duration(seconds: 3),
      );

      await tester.tap(find.text('Wake Up'));
      await tester.pump();

      expect(game.controller.isSleeping, isFalse);
      expect(find.text('Wake Up'), findsNothing);

      await tester.tap(find.text('Sleep Now'));
      await tester.pump();
      expect(game.controller.isSleeping, isTrue);

      await tester.pumpWidget(
        buildTestApp(
          key: const ValueKey('restarted'),
          audio: audio,
          clock: clock,
          settings: store,
        ),
      );
      await tester.pump();
      await tester.tap(find.bySemanticsLabel('Dig Site'));
      await tester.pump();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      final restartedGame = tester
          .widget<GameWidget<PlayboxWorldGame>>(
            find.byType(GameWidget<PlayboxWorldGame>),
          )
          .game!;
      expect(restartedGame.controller.isSleeping, isTrue);
      expect(
        restartedGame.backgroundColor(),
        equals(PlayboxWorldGame.nightSkyColor),
      );
    },
  );

  testWidgets(
    'Fire Station canvas supports anchored Fire Truck siren, tap/drag water spray extinguishing, empty splash, and replacement spawns',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1366, 1024));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final audio = _FakeAudioPort();
      final clock = _FakeClock(DateTime(2026, 12, 6, 10, 0));

      await tester.pumpWidget(buildTestApp(audio: audio, clock: clock));
      await tester.pump();

      await tester.tap(find.bySemanticsLabel('Fire Station'));
      await tester.pump();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pump(const Duration(milliseconds: 50));
      audio.played.clear();

      final game = tester
          .widget<GameWidget<FireStationGame>>(
            find.byType(GameWidget<FireStationGame>),
          )
          .game!;

      await tester.tapAt(game.controller.truckPosition);
      await tester.pump(const Duration(milliseconds: 50));
      expect(game.controller.isTruckReacting, isTrue);
      expect(audio.played.last.cue, equals(SoundCue.fireTruckSiren));

      clock.advance(const Duration(seconds: 2));
      await tester.pump(const Duration(milliseconds: 50));
      expect(game.controller.isTruckReacting, isFalse);
      audio.played.clear();

      final initialCount = game.controller.activeFires.length;
      final firstFire = game.controller.activeFires.first;
      await tester.tapAt(firstFire.position);
      await tester.pump(const Duration(milliseconds: 50));
      expect(game.controller.isSlotActive(firstFire.slotIndex), isFalse);
      expect(audio.played.last.cue, equals(SoundCue.waterSpray));

      audio.played.clear();
      await tester.tapAt(const Offset(900, 170));
      await tester.pump(const Duration(milliseconds: 50));
      expect(audio.played.last.cue, equals(SoundCue.waterSpray));

      clock.advance(const Duration(seconds: 1));
      await tester.pump(const Duration(milliseconds: 50));
      expect(game.controller.activeFires.length, equals(initialCount));
    },
  );

  testWidgets(
    'Dig Site canvas supports Excavator scoop, Dump Truck haul/tip, Crane 3-block stack/knock, Traffic Cone wobble, and Wind-Down',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1366, 1024));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final audio = _FakeAudioPort();
      final clock = _FakeClock(DateTime(2026, 12, 6, 10, 0));

      await tester.pumpWidget(buildTestApp(audio: audio, clock: clock));
      await tester.pump();

      await tester.tap(find.bySemanticsLabel('Dig Site'));
      await tester.pump();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pump(const Duration(milliseconds: 50));
      audio.played.clear();

      final game = tester
          .widget<GameWidget<PlayboxWorldGame>>(
            find.byType(GameWidget<PlayboxWorldGame>),
          )
          .game!;
      expect(
        game.world.children.whereType<DigSiteBackdrop>(),
        isNotEmpty,
      );

      final excavatorStart = game.controller.toy(ToyId.excavator).position;
      final moundsPos =
          game.controller.hotspot(HotspotId.dirtMounds).definition.position;
      final excavatorDrag = await tester.startGesture(excavatorStart);
      await tester.pump(const Duration(milliseconds: 20));
      await excavatorDrag.moveBy(moundsPos - excavatorStart);
      await tester.pump(const Duration(milliseconds: 20));
      await excavatorDrag.up();
      await tester.pump(const Duration(milliseconds: 50));

      expect(game.controller.hotspot(HotspotId.dirtMounds).isActive, isFalse);
      expect(game.controller.hotspot(HotspotId.dirtMounds).count, equals(1));
      expect(audio.played.last.cue, equals(SoundCue.excavatorScoop));
      expect(
        game.world.children.whereType<ParticleSystemComponent>(),
        isNotEmpty,
      );

      final parkExcavator = await tester.startGesture(
        game.controller.toy(ToyId.excavator).position,
      );
      await tester.pump(const Duration(milliseconds: 20));
      await parkExcavator.moveBy(const Offset(-280, 0));
      await tester.pump(const Duration(milliseconds: 20));
      await parkExcavator.up();
      await tester.pump(const Duration(milliseconds: 50));

      final truckStart = game.controller.toy(ToyId.dumpTruck).position;
      final truckLoadDrag = await tester.startGesture(truckStart);
      await tester.pump(const Duration(milliseconds: 20));
      await truckLoadDrag.moveBy(moundsPos - truckStart);
      await tester.pump(const Duration(milliseconds: 20));
      await truckLoadDrag.up();
      await tester.pump(const Duration(milliseconds: 50));

      expect(game.controller.toy(ToyId.dumpTruck).loadCount, equals(1));
      expect(game.controller.hotspot(HotspotId.dirtMounds).count, equals(0));
      expect(audio.played.last.cue, equals(SoundCue.dumpTruckLoad));

      final truckDriveOff = await tester.startGesture(
        game.controller.toy(ToyId.dumpTruck).position,
      );
      await tester.pump(const Duration(milliseconds: 20));
      await truckDriveOff.moveBy(const Offset(260, 0));
      await tester.pump(const Duration(milliseconds: 20));
      await truckDriveOff.up();
      await tester.pump(const Duration(milliseconds: 50));

      await tester.tapAt(game.controller.toy(ToyId.dumpTruck).position);
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pump(const Duration(milliseconds: 20));
      expect(game.controller.toy(ToyId.dumpTruck).loadCount, equals(0));
      expect(game.controller.toy(ToyId.dumpTruck).isReacting, isTrue);
      expect(audio.played.last.cue, equals(SoundCue.dumpTruckRumble));
      final dumpTruckComp = game.world.children
          .whereType<ToyComponent>()
          .firstWhere((c) => c.toyId == ToyId.dumpTruck);
      expect(dumpTruckComp.children.whereType<ScaleEffect>(), isNotEmpty);

      final padPos =
          game.controller.hotspot(HotspotId.blockPad).definition.position;
      final craneRest =
          game.controller.toy(ToyId.crane).definition.initialPosition;
      for (var i = 0; i < 3; i++) {
        final cranePos = game.controller.toy(ToyId.crane).position;
        final stackDrag = await tester.startGesture(cranePos);
        await tester.pump(const Duration(milliseconds: 20));
        await stackDrag.moveBy(padPos - cranePos);
        await tester.pump(const Duration(milliseconds: 20));
        await stackDrag.moveBy(craneRest - padPos);
        await tester.pump(const Duration(milliseconds: 20));
        await stackDrag.up();
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(game.controller.hotspot(HotspotId.blockPad).count, equals(3));
      expect(audio.played.last.cue, equals(SoundCue.craneStack));

      await tester.tapAt(padPos);
      await tester.pump(const Duration(milliseconds: 50));
      expect(game.controller.hotspot(HotspotId.blockPad).count, equals(0));
      expect(audio.played.last.cue, equals(SoundCue.blockKnock));

      final stackOneDrag = await tester.startGesture(
        game.controller.toy(ToyId.crane).position,
      );
      await tester.pump(const Duration(milliseconds: 20));
      await stackOneDrag.moveBy(
        padPos - game.controller.toy(ToyId.crane).position,
      );
      await tester.pump(const Duration(milliseconds: 20));
      await stackOneDrag.moveBy(craneRest - padPos);
      await tester.pump(const Duration(milliseconds: 20));
      await stackOneDrag.up();
      await tester.pump(const Duration(milliseconds: 50));
      expect(game.controller.hotspot(HotspotId.blockPad).count, equals(1));

      await tester.tapAt(game.controller.toy(ToyId.crane).position);
      await tester.pump(const Duration(milliseconds: 50));
      expect(game.controller.hotspot(HotspotId.blockPad).count, equals(0));
      expect(audio.played.last.cue, equals(SoundCue.blockKnock));

      final conePos =
          game.controller.hotspot(HotspotId.trafficCone).definition.position;
      await tester.tapAt(conePos);
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pump(const Duration(milliseconds: 20));
      expect(game.controller.hotspot(HotspotId.trafficCone).isReacting, isTrue);
      expect(audio.played.last.cue, equals(SoundCue.trafficConeBeep));
      final coneComp = game.world.children
          .whereType<HotspotComponent>()
          .firstWhere((c) => c.hotspotId == HotspotId.trafficCone);
      expect(coneComp.children.whereType<RotateEffect>(), isNotEmpty);

      clock.advance(const Duration(seconds: 5));
      await tester.pump(const Duration(seconds: 1));
      expect(game.controller.hotspot(HotspotId.dirtMounds).isActive, isTrue);
    },
  );

  testWidgets(
    'Flame canvas tolerates resting palm and secondary touches during active Toy drags and keeps initial targets unobstructed',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1366, 1024));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final audio = _FakeAudioPort();
      final clock = _FakeClock(DateTime(2026, 12, 6, 9, 0));

      await tester.pumpWidget(buildTestApp(audio: audio, clock: clock));
      await tester.pump();
      await tester.tap(find.bySemanticsLabel('Fire Station'));
      await tester.pump();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      final fireGame = tester
          .widget<GameWidget<FireStationGame>>(
            find.byType(GameWidget<FireStationGame>),
          )
          .game!;

      final palmBefore = await tester.startGesture(const Offset(680, 220));
      await tester.pump(const Duration(milliseconds: 20));
      await palmBefore.moveBy(const Offset(12, 6));
      await tester.pump(const Duration(milliseconds: 20));

      final activeFires = fireGame.controller.activeFires.toList();
      final sweep = await tester.startGesture(activeFires[0].position);
      await tester.pump(const Duration(milliseconds: 20));
      await sweep.moveTo(activeFires[1].position);
      await tester.pump(const Duration(milliseconds: 20));
      await sweep.up();
      await palmBefore.up();
      await tester.pump(const Duration(milliseconds: 20));

      expect(
        fireGame.controller.isSlotActive(activeFires[0].slotIndex),
        isFalse,
      );
      expect(
        fireGame.controller.isSlotActive(activeFires[1].slotIndex),
        isFalse,
      );

      await _holdAndAdvance(
        tester,
        clock,
        find.byType(HomeHoldButton),
        const Duration(milliseconds: 900),
      );

      await tester.tap(find.bySemanticsLabel('Dig Site'));
      await tester.pump();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      final digGame = tester
          .widget<GameWidget<PlayboxWorldGame>>(
            find.byType(GameWidget<PlayboxWorldGame>),
          )
          .game!;
      final conePos =
          digGame.controller.hotspot(HotspotId.trafficCone).definition.position;
      await tester.tapAt(conePos);
      await tester.pump(const Duration(milliseconds: 50));
      expect(
        digGame.controller.hotspot(HotspotId.trafficCone).isReacting,
        isTrue,
      );
    },
  );
}
