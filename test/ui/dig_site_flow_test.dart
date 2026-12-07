import 'package:flame/components.dart' show ParticleSystemComponent;
import 'package:flame/effects.dart';
import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:playbox/controllers/construction_controller.dart';
import 'package:playbox/flame/construction_game.dart';
import 'package:playbox/flame/dig_site_backdrop.dart';
import 'package:playbox/ports/audio_port.dart';
import 'package:playbox/ports/clock.dart';
import 'package:playbox/ports/settings_store.dart';
import 'package:playbox/ui/dig_site_stage.dart';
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

Future<ConstructionGame> _enterDigSite(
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

  await tester.tap(find.bySemanticsLabel('Dig Site'));
  await tester.pump();
  await tester.pump();
  await pumpStorybookFade(tester);
  await tester.pump(const Duration(milliseconds: 50));

  return tester
      .widget<GameWidget<ConstructionGame>>(
        find.byType(GameWidget<ConstructionGame>),
      )
      .game!;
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

Future<void> _tapControl(WidgetTester tester, Finder target) async {
  final gesture = await tester.startGesture(tester.getCenter(target));
  await tester.pump(const Duration(milliseconds: 20));
  await gesture.up();
  await tester.pump(const Duration(milliseconds: 50));
}

void main() {
  testWidgets(
    'entering Dig Site renders single active Excavator, zero Text widgets, and top-center switcher clear of Home and Parent Gate',
    (tester) async {
      final audio = _FakeAudioPort();
      final clock = _FakeClock(DateTime(2026, 12, 7, 10, 0));

      final game = await _enterDigSite(tester, audio: audio, clock: clock);

      expect(audio.played.single.cue, equals(SoundCue.digSiteEntry));
      expect(find.byType(DigSiteStage), findsOneWidget);
      expect(find.byType(Text), findsNothing);
      expect(game.world.children.whereType<DigSiteBackdrop>(), isNotEmpty);
      expect(
        game.world.children.whereType<DirtMoundComponent>().length,
        equals(2),
      );
      expect(
        game.world.children.whereType<ConstructionVehicleComponent>().length,
        equals(1),
      );
      expect(
        game.controller.activeVehicle,
        equals(ConstructionVehicle.excavator),
      );

      final homeRect = tester.getRect(find.byType(HomeHoldButton));
      final gateRect = tester.getRect(find.bySemanticsLabel('Parent Gate'));
      final switcherRect = tester.getRect(find.byType(VehicleSwitcherBar));
      expect(switcherRect.left, greaterThan(homeRect.right + 16));
      expect(switcherRect.right, lessThan(gateRect.left - 16));
      expect(switcherRect.center.dx, closeTo(1366 / 2, 1.0));
      expect(switcherRect.top, lessThan(120));

      expect(find.bySemanticsLabel('Excavator'), findsOneWidget);
      expect(find.bySemanticsLabel('Dump Truck'), findsOneWidget);
      expect(find.bySemanticsLabel('Crane'), findsOneWidget);
      expect(find.bySemanticsLabel('Drive Left'), findsOneWidget);
      expect(find.bySemanticsLabel('Drive Right'), findsOneWidget);
      expect(find.bySemanticsLabel('Vehicle Action'), findsOneWidget);
    },
  );

  testWidgets(
    'Dig Site controls lay out cleanly without overlap on compact landscape size',
    (tester) async {
      final audio = _FakeAudioPort();
      final clock = _FakeClock(DateTime(2026, 12, 7, 10, 0));

      await _enterDigSite(
        tester,
        audio: audio,
        clock: clock,
        surfaceSize: const Size(667, 375),
      );

      expect(tester.takeException(), isNull);
      expect(find.byType(Text), findsNothing);

      final homeRect = tester.getRect(find.byType(HomeHoldButton));
      final gateRect = tester.getRect(find.bySemanticsLabel('Parent Gate'));
      final switcherRect = tester.getRect(find.byType(VehicleSwitcherBar));
      expect(switcherRect.left, greaterThan(homeRect.right + 8));
      expect(switcherRect.right, lessThan(gateRect.left - 8));
    },
  );

  testWidgets(
    'hold drive buttons move active vehicle horizontally, flip facing, clamp bounds, and support Excavator mound scooping + regrow',
    (tester) async {
      final audio = _FakeAudioPort();
      final clock = _FakeClock(DateTime(2026, 12, 7, 10, 0));
      final game = await _enterDigSite(tester, audio: audio, clock: clock);
      audio.played.clear();

      await _tapControl(tester, find.bySemanticsLabel('Vehicle Action'));
      expect(audio.played.last.cue, equals(SoundCue.excavatorScoop));
      expect(
        game.world.children.whereType<ParticleSystemComponent>(),
        isNotEmpty,
      );
      expect(game.controller.dirtMounds.every((m) => m.isActive), isTrue);

      final driveLeft = await tester.startGesture(
        tester.getCenter(find.bySemanticsLabel('Drive Left')),
      );
      for (var i = 0; i < 18; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      await driveLeft.up();
      await tester.pump(const Duration(milliseconds: 50));

      expect(game.controller.facingLeft, isTrue);
      expect(game.controller.vehicleX, lessThan(520.0));

      await _tapControl(tester, find.bySemanticsLabel('Vehicle Action'));
      expect(game.controller.dirtMounds[0].isActive, isFalse);
      expect(game.controller.dirtMounds[1].isActive, isTrue);

      clock.advance(const Duration(seconds: 3));
      await tester.pump(const Duration(milliseconds: 50));
      expect(game.controller.dirtMounds[0].isActive, isTrue);

      final driveRight = await tester.startGesture(
        tester.getCenter(find.bySemanticsLabel('Drive Right')),
      );
      for (var i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      await driveRight.up();
      await tester.pump(const Duration(milliseconds: 50));

      expect(game.controller.facingRight, isTrue);
      expect(game.controller.vehicleX, greaterThan(683.0));
    },
  );

  testWidgets(
    'Dump Truck 2-press load/dump loop, Crane 4-block stack + canvas tap smash, and direct vehicle tap work end to end',
    (tester) async {
      final audio = _FakeAudioPort();
      final clock = _FakeClock(DateTime(2026, 12, 7, 10, 0));
      final game = await _enterDigSite(tester, audio: audio, clock: clock);
      audio.played.clear();

      await _tapControl(tester, find.bySemanticsLabel('Dump Truck'));
      expect(
        game.controller.activeVehicle,
        equals(ConstructionVehicle.dumpTruck),
      );
      expect(audio.played.last.cue, equals(SoundCue.digSiteEntry));

      await _tapControl(tester, find.bySemanticsLabel('Vehicle Action'));
      expect(game.controller.isDumpTruckLoaded, isTrue);
      expect(audio.played.last.cue, equals(SoundCue.dumpTruckLoad));
      expect(
        game.vehicleComponent.children.whereType<ScaleEffect>(),
        isNotEmpty,
      );

      await tester.tapAt(game.controller.vehiclePosition);
      await tester.pump(const Duration(milliseconds: 50));
      expect(game.controller.isDumpTruckLoaded, isFalse);
      expect(audio.played.last.cue, equals(SoundCue.dumpTruckRumble));

      await _tapControl(tester, find.bySemanticsLabel('Crane'));
      expect(game.controller.activeVehicle, equals(ConstructionVehicle.crane));

      for (var expectedHeight = 1; expectedHeight <= 4; expectedHeight++) {
        await _tapControl(tester, find.bySemanticsLabel('Vehicle Action'));
        expect(game.controller.craneStackHeight, equals(expectedHeight));
        expect(audio.played.last.cue, equals(SoundCue.craneStack));
      }

      await _tapControl(tester, find.bySemanticsLabel('Vehicle Action'));
      expect(game.controller.craneStackHeight, equals(0));
      expect(audio.played.last.cue, equals(SoundCue.blockKnock));

      await _tapControl(tester, find.bySemanticsLabel('Vehicle Action'));
      await _tapControl(tester, find.bySemanticsLabel('Vehicle Action'));
      expect(game.controller.craneStackHeight, equals(2));

      final stackCenter = Offset(
        game.blockStackComponent.position.x,
        game.blockStackComponent.position.y,
      );
      await tester.tapAt(stackCenter);
      await tester.pump(const Duration(milliseconds: 50));
      expect(game.controller.craneStackHeight, equals(0));
      expect(audio.played.last.cue, equals(SoundCue.blockKnock));

      await _tapControl(tester, find.bySemanticsLabel('Vehicle Action'));
      expect(game.controller.craneStackHeight, equals(1));

      await _tapControl(tester, find.bySemanticsLabel('Excavator'));
      expect(game.controller.craneStackHeight, equals(0));
    },
  );

  testWidgets(
    'tapping Crane center stacks blocks at heights 1 to 3 without smashing, while tapping rendered blocks smashes to 0',
    (tester) async {
      final audio = _FakeAudioPort();
      final clock = _FakeClock(DateTime(2026, 12, 7, 10, 0));
      final game = await _enterDigSite(tester, audio: audio, clock: clock);
      audio.played.clear();

      await _tapControl(tester, find.bySemanticsLabel('Crane'));
      expect(game.controller.activeVehicle, equals(ConstructionVehicle.crane));

      for (var expectedHeight = 1; expectedHeight <= 4; expectedHeight++) {
        await tester.tapAt(game.controller.vehiclePosition);
        await tester.pump(const Duration(milliseconds: 50));
        expect(game.controller.craneStackHeight, equals(expectedHeight));
        expect(audio.played.last.cue, equals(SoundCue.craneStack));
      }

      final renderedStackPoint = game.controller.craneStackPosition!;
      await tester.tapAt(renderedStackPoint);
      await tester.pump(const Duration(milliseconds: 50));
      expect(game.controller.craneStackHeight, equals(0));
      expect(audio.played.last.cue, equals(SoundCue.blockKnock));

      await _tapControl(tester, find.bySemanticsLabel('Vehicle Action'));
      expect(game.controller.craneStackHeight, equals(1));

      final craneVisualCenter = Offset(
        game.vehicleComponent.position.x,
        game.vehicleComponent.position.y,
      );
      await tester.tapAt(craneVisualCenter);
      await tester.pump(const Duration(milliseconds: 50));
      expect(game.controller.craneStackHeight, equals(2));
      expect(audio.played.last.cue, equals(SoundCue.craneStack));

      await tester.tapAt(craneVisualCenter);
      await tester.pump(const Duration(milliseconds: 50));
      expect(game.controller.craneStackHeight, equals(3));
      expect(audio.played.last.cue, equals(SoundCue.craneStack));

      await tester.tapAt(game.controller.craneStackPosition!);
      await tester.pump(const Duration(milliseconds: 50));
      expect(game.controller.craneStackHeight, equals(0));
      expect(audio.played.last.cue, equals(SoundCue.blockKnock));

      final driveLeft = await tester.startGesture(
        tester.getCenter(find.bySemanticsLabel('Drive Left')),
      );
      await tester.pump(const Duration(milliseconds: 100));
      await driveLeft.up();
      await tester.pump(const Duration(milliseconds: 50));
      expect(game.controller.facingLeft, isTrue);

      for (var expectedHeight = 1; expectedHeight <= 4; expectedHeight++) {
        await tester.tapAt(game.controller.vehiclePosition);
        await tester.pump(const Duration(milliseconds: 50));
        expect(game.controller.craneStackHeight, equals(expectedHeight));
        expect(audio.played.last.cue, equals(SoundCue.craneStack));
      }

      await tester.tapAt(game.controller.craneStackPosition!);
      await tester.pump(const Duration(milliseconds: 50));
      expect(game.controller.craneStackHeight, equals(0));
      expect(audio.played.last.cue, equals(SoundCue.blockKnock));
    },
  );

  testWidgets(
    'rapid consecutive Dig Site Action taps under 650ms still trigger fresh bounce and Excavator scoop animations',
    (tester) async {
      final audio = _FakeAudioPort();
      final clock = _FakeClock(DateTime(2026, 12, 7, 10, 0));
      final game = await _enterDigSite(tester, audio: audio, clock: clock);
      audio.played.clear();

      await _tapControl(tester, find.bySemanticsLabel('Vehicle Action'));
      expect(game.controller.isReacting, isTrue);
      final firstScale =
          game.vehicleComponent.children.whereType<ScaleEffect>().single;
      expect(
        game.vehicleComponent.children.whereType<RotateEffect>(),
        hasLength(1),
      );

      clock.advance(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 100));
      await _tapControl(tester, find.bySemanticsLabel('Vehicle Action'));
      final replacedScale =
          game.vehicleComponent.children.whereType<ScaleEffect>().single;
      expect(replacedScale, isNot(same(firstScale)));
      expect(
        game.vehicleComponent.children.whereType<RotateEffect>(),
        hasLength(1),
      );

      clock.advance(const Duration(milliseconds: 350));
      for (var i = 0; i < 7; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(game.controller.isReacting, isTrue);
      expect(
        game.vehicleComponent.children.whereType<ScaleEffect>(),
        isEmpty,
      );
      expect(
        game.vehicleComponent.children.whereType<RotateEffect>(),
        isEmpty,
      );

      await _tapControl(tester, find.bySemanticsLabel('Vehicle Action'));
      expect(
        game.vehicleComponent.children.whereType<ScaleEffect>(),
        hasLength(1),
      );
      expect(
        game.vehicleComponent.children.whereType<RotateEffect>(),
        hasLength(1),
      );

      await _tapControl(tester, find.bySemanticsLabel('Dump Truck'));
      await _tapControl(tester, find.bySemanticsLabel('Vehicle Action'));
      expect(game.controller.isDumpTruckLoaded, isTrue);
      clock.advance(const Duration(milliseconds: 350));
      for (var i = 0; i < 7; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(game.controller.isReacting, isTrue);
      expect(
        game.vehicleComponent.children.whereType<ScaleEffect>(),
        isEmpty,
      );

      await _tapControl(tester, find.bySemanticsLabel('Vehicle Action'));
      expect(game.controller.isDumpTruckLoaded, isFalse);
      expect(game.controller.isDumpTruckTipping, isTrue);
      expect(
        game.vehicleComponent.children.whereType<ScaleEffect>(),
        hasLength(1),
      );
    },
  );

  testWidgets(
    'multi-touch supports holding a drive button while tapping Action and resting a palm elsewhere',
    (tester) async {
      final audio = _FakeAudioPort();
      final clock = _FakeClock(DateTime(2026, 12, 7, 10, 0));
      final game = await _enterDigSite(tester, audio: audio, clock: clock);
      audio.played.clear();

      final startX = game.controller.vehicleX;
      final restingPalm = await tester.startGesture(const Offset(680, 260));
      await tester.pump(const Duration(milliseconds: 20));

      final driveRight = await tester.startGesture(
        tester.getCenter(find.bySemanticsLabel('Drive Right')),
      );
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 100));
      final midX = game.controller.vehicleX;
      expect(midX, greaterThan(startX));

      final actionPress = await tester.startGesture(
        tester.getCenter(find.bySemanticsLabel('Vehicle Action')),
      );
      await tester.pump(const Duration(milliseconds: 50));
      await actionPress.up();
      await tester.pump(const Duration(milliseconds: 100));

      expect(audio.played.last.cue, equals(SoundCue.excavatorScoop));
      expect(game.controller.isDrivingRight, isTrue);
      expect(game.controller.vehicleX, greaterThan(midX));

      await driveRight.up();
      await restingPalm.up();
      await tester.pump(const Duration(milliseconds: 50));
      expect(game.controller.isDriving, isFalse);
    },
  );

  testWidgets(
    'Wind-Down hides Dig Site controls, stops driving, dims sky with yawn/chime taps, and Wake Up restores controls',
    (tester) async {
      final audio = _FakeAudioPort();
      final clock = _FakeClock(DateTime(2026, 12, 7, 19, 30));
      final game = await _enterDigSite(tester, audio: audio, clock: clock);
      audio.played.clear();

      final driveRight = await tester.startGesture(
        tester.getCenter(find.bySemanticsLabel('Drive Right')),
      );
      await tester.pump(const Duration(milliseconds: 50));
      expect(game.controller.isDrivingRight, isTrue);

      await _holdAndAdvance(
        tester,
        clock,
        find.bySemanticsLabel('Parent Gate'),
        const Duration(seconds: 3),
      );
      expect(find.text('Parent Corner'), findsOneWidget);

      await tester.tap(find.text('Sleep Now'));
      await tester.pump();
      await tester.tap(find.byTooltip('Close Parent Corner'));
      await tester.pump();
      await driveRight.up();
      await tester.pump();

      expect(game.controller.isSleeping, isTrue);
      expect(game.controller.isDriving, isFalse);
      expect(game.backgroundColor(), equals(ConstructionGame.nightSkyColor));
      expect(find.byType(VehicleSwitcherBar), findsNothing);
      expect(find.byType(DriveControlPad), findsNothing);
      expect(find.byType(VehicleActionButton), findsNothing);

      await tester.tapAt(const Offset(683, 420));
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tapAt(const Offset(683, 420));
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
      expect(find.byType(VehicleSwitcherBar), findsOneWidget);
      expect(find.byType(DriveControlPad), findsOneWidget);
      expect(find.byType(VehicleActionButton), findsOneWidget);

      await _holdAndAdvance(
        tester,
        clock,
        find.byType(HomeHoldButton),
        const Duration(milliseconds: 800),
      );
      await pumpStorybookFade(tester);
      expect(find.byType(DigSiteStage), findsNothing);
      expect(find.bySemanticsLabel('Dig Site'), findsOneWidget);
    },
  );
}
