import 'package:flame/components.dart'
    show Component, ParticleSystemComponent, PositionComponent;
import 'package:flame/effects.dart';
import 'package:flame/game.dart';
import 'package:flame/particles.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:playbox/controllers/construction_controller.dart';
import 'package:playbox/flame/construction_game.dart';
import 'package:playbox/flame/construction_vehicles.dart';
import 'package:playbox/flame/dig_site_backdrop.dart';
import 'package:playbox/flame/night_tint.dart';
import 'package:playbox/flame/rive_actor_slot.dart';
import 'package:playbox/flame/world_stage_primitives.dart';
import 'package:playbox/ports/audio_port.dart';
import 'package:playbox/ports/clock.dart';
import 'package:playbox/ports/rive_actor_contracts.dart';
import 'package:playbox/ports/rive_actor_port.dart';
import 'package:playbox/ports/settings_store.dart';
import 'package:playbox/ui/dig_site_stage.dart';
import 'package:playbox/ui/home_button.dart';
import 'package:playbox/ui/playbox_app.dart';
import 'package:playbox/ui/storybook_palette.dart';
import 'package:playbox/worlds/world_assets.dart';

import '../helpers/fake_rive_actor_port.dart';
import '../helpers/home_button.dart';
import '../helpers/raster.dart';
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
  RiveActorPort riveActors = const NoRiveActorPort(),
  Size surfaceSize = const Size(1366, 1024),
}) async {
  await tester.binding.setSurfaceSize(surfaceSize);
  addTearDown(() => tester.binding.setSurfaceSize(null));

  await tester.pumpWidget(
    PlayboxApp(
      audio: audio,
      clock: clock,
      settings: settings ?? InMemorySettingsStore(),
      riveActors: riveActors,
    ),
  );
  await tester.pump();
  return _openDigSite(tester);
}

Future<ConstructionGame> _openDigSite(WidgetTester tester) async {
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

Future<void> _setWindDown(
  WidgetTester tester,
  _FakeClock clock, {
  required bool asleep,
}) async {
  await _holdAndAdvance(
    tester,
    clock,
    find.bySemanticsLabel('Parent Gate'),
    const Duration(seconds: 3),
  );
  await tester.tap(find.text(asleep ? 'Sleep Now' : 'Wake Up'));
  await tester.pump();
  await tester.tap(find.byTooltip('Close Parent Corner'));
  await tester.pump();
}

Future<void> _pumpSeconds(WidgetTester tester, double seconds) async {
  final steps = (seconds * 10).round();
  for (var i = 0; i < steps; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _tapControl(WidgetTester tester, Finder target) async {
  final gesture = await tester.startGesture(tester.getCenter(target));
  await tester.pump(const Duration(milliseconds: 20));
  await gesture.up();
  await tester.pump(const Duration(milliseconds: 50));
}

typedef _VehicleSlot = RiveActorSlot<VehicleToyComponent>;

List<_VehicleSlot> _slotsOf(ConstructionGame game) =>
    game.vehicleComponent.children.whereType<_VehicleSlot>().toList();

_VehicleSlot _slotFor(ConstructionGame game, RiveActorContract contract) =>
    _slotsOf(game).singleWhere((slot) => slot.contract == contract);

FakeRiveActorBinding _bindingFor(
  FakeRiveActorPort port,
  RiveActorContract contract,
) => port.bindings.singleWhere((binding) => binding.contract == contract);

Future<void> _settleRiveSwap(WidgetTester tester, ConstructionGame game) async {
  await tester.runAsync(() => game.preloadSprites());
  await tester.pump();
  await tester.pump();
  await tester.pump();
  for (final slot in _slotsOf(game)) {
    expect(slot.isShowingRive, isTrue, reason: slot.contract.assetPath);
  }
}

void _expectNoFlameEffects(ConstructionGame game) {
  final slots = _slotsOf(game);
  final components = <Component>[
    game.vehicleComponent,
    for (final slot in slots) ...[slot, slot.fallback],
  ];
  for (final component in components) {
    expect(
      component.children.whereType<ScaleEffect>(),
      isEmpty,
      reason: '$component',
    );
    expect(
      component.children.whereType<RotateEffect>(),
      isEmpty,
      reason: '$component',
    );
  }
}

Rect _fittedVehicleRect(ConstructionGame game) {
  final vehicle = game.vehicleComponent;
  final box = Rect.fromCenter(
    center: Offset(vehicle.position.x, vehicle.position.y),
    width: vehicle.size.x,
    height: vehicle.size.y,
  );
  return vehicle.activeToy.fittedSpriteRect(box);
}

int _countOf(FakeRiveActorBinding binding, String call) =>
    binding.calls.where((c) => c == call).length;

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

      final homeRect = tester.getRect(find.byType(HomeButton));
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

      final homeRect = tester.getRect(find.byType(HomeButton));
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
        game.vehicleComponent.activeToy.children.whereType<ScaleEffect>(),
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
      final firstScale = game.vehicleComponent.activeToy.children
          .whereType<ScaleEffect>()
          .single;
      expect(
        game.vehicleComponent.activeToy.children.whereType<RotateEffect>(),
        hasLength(1),
      );

      clock.advance(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 100));
      await _tapControl(tester, find.bySemanticsLabel('Vehicle Action'));
      final replacedScale = game.vehicleComponent.activeToy.children
          .whereType<ScaleEffect>()
          .single;
      expect(replacedScale, isNot(same(firstScale)));
      expect(
        game.vehicleComponent.activeToy.children.whereType<RotateEffect>(),
        hasLength(1),
      );

      clock.advance(const Duration(milliseconds: 350));
      for (var i = 0; i < 7; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(game.controller.isReacting, isTrue);
      expect(game.vehicleComponent.activeToy.children.whereType<ScaleEffect>(), isEmpty);
      expect(game.vehicleComponent.activeToy.children.whereType<RotateEffect>(), isEmpty);

      await _tapControl(tester, find.bySemanticsLabel('Vehicle Action'));
      expect(
        game.vehicleComponent.activeToy.children.whereType<ScaleEffect>(),
        hasLength(1),
      );
      expect(
        game.vehicleComponent.activeToy.children.whereType<RotateEffect>(),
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
      expect(game.vehicleComponent.activeToy.children.whereType<ScaleEffect>(), isEmpty);

      await _tapControl(tester, find.bySemanticsLabel('Vehicle Action'));
      expect(game.controller.isDumpTruckLoaded, isFalse);
      expect(game.controller.isDumpTruckTipping, isTrue);
      expect(
        game.vehicleComponent.activeToy.children.whereType<ScaleEffect>(),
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

      await tapHomeToReturn(tester);
      await pumpStorybookFade(tester);
      expect(find.byType(DigSiteStage), findsNothing);
      expect(find.bySemanticsLabel('Dig Site'), findsOneWidget);
    },
  );

  testWidgets('each Dig Site vehicle has a slot and only the active one shows', (
    tester,
  ) async {
    final audio = _FakeAudioPort();
    final clock = _FakeClock(DateTime(2026, 12, 7, 10, 0));
    final game = await _enterDigSite(tester, audio: audio, clock: clock);
    await tester.runAsync(() => game.preloadSprites());
    await tester.pump();

    final vehicle = game.vehicleComponent;
    final slots = _slotsOf(game);
    expect(
      slots.map((slot) => slot.contract),
      unorderedEquals([
        RiveActorContracts.excavator,
        RiveActorContracts.dumpTruck,
        RiveActorContracts.crane,
      ]),
    );
    for (final slot in slots) {
      expect(slot.fallback.parent, same(slot));
      expect(slot.isShowingRive, isFalse);
    }

    final stops = [
      ('Excavator', RiveActorContracts.excavator, isA<ExcavatorToy>()),
      ('Dump Truck', RiveActorContracts.dumpTruck, isA<DumpTruckToy>()),
      ('Crane', RiveActorContracts.crane, isA<CraneToy>()),
    ];
    for (final (label, contract, toyType) in stops) {
      await _tapControl(tester, find.bySemanticsLabel(label));

      final visible = {
        for (final slot in _slotsOf(game)) slot.contract: slot.isVisible,
      };
      expect(visible, {
        for (final (_, other, _) in stops) other: other == contract,
      }, reason: label);
      expect(vehicle.activeToy, toyType, reason: label);
      expect(vehicle.activeToy.size, equals(vehicle.size), reason: label);
      expect(
        _slotFor(game, contract).position,
        equals(vehicle.size / 2),
        reason: label,
      );

      final pixels = await tester.runAsync(() => rasterize(vehicle.renderTree));
      final drawn = litBounds(pixels!, 1366);
      final fitted = _fittedVehicleRect(game).inflate(1);
      expect(drawn.isEmpty, isFalse, reason: '$label draws nothing');
      expect(
        fitted.contains(drawn.topLeft) && fitted.contains(drawn.bottomRight),
        isTrue,
        reason: '$label drew $drawn outside its fitted sprite $fitted',
      );
    }
  });

  testWidgets('Rive vehicles receive their state and only an active Crane reacts', (
    tester,
  ) async {
    final audio = _FakeAudioPort();
    final clock = _FakeClock(DateTime(2026, 12, 7, 10, 0));
    final rive = FakeRiveActorPort();
    final game = await _enterDigSite(
      tester,
      audio: audio,
      clock: clock,
      riveActors: rive,
    );
    await _settleRiveSwap(tester, game);

    expect(rive.bindings, hasLength(3));
    final excavator = _bindingFor(rive, RiveActorContracts.excavator);
    final dumpTruck = _bindingFor(rive, RiveActorContracts.dumpTruck);
    final crane = _bindingFor(rive, RiveActorContracts.crane);
    final facing = 'bool:facingRight:${game.controller.facingRight}';
    final common = ['bool:isSleeping:false', facing, 'bool:isDriving:false'];
    expect(excavator.calls, containsAllInOrder([...common, 'apply']));
    expect(
      dumpTruck.calls,
      containsAllInOrder([
        ...common,
        'bool:isLoaded:false',
        'bool:isTipping:false',
        'apply',
      ]),
    );
    expect(
      crane.calls,
      containsAllInOrder([
        ...common,
        'number:stackHeight:0.0',
        'bool:isReacting:false',
        'apply',
      ]),
    );

    final driveLeft = await tester.startGesture(
      tester.getCenter(find.bySemanticsLabel('Drive Left')),
    );
    await tester.pump(const Duration(milliseconds: 50));
    for (final binding in rive.bindings) {
      expect(binding.calls, contains('bool:isDriving:true'));
      expect(binding.calls, contains('bool:facingRight:false'));
    }
    await driveLeft.up();
    await tester.pump(const Duration(milliseconds: 50));
    for (final binding in rive.bindings) {
      expect(binding.calls.last, equals('bool:isDriving:false'));
    }

    await _tapControl(tester, find.bySemanticsLabel('Vehicle Action'));
    expect(game.controller.isReacting, isTrue);
    expect(crane.calls, isNot(contains('bool:isReacting:true')));

    await _tapControl(tester, find.bySemanticsLabel('Dump Truck'));
    await _tapControl(tester, find.bySemanticsLabel('Vehicle Action'));
    expect(game.controller.isReacting, isTrue);
    expect(dumpTruck.calls, contains('bool:isLoaded:true'));
    expect(crane.calls, isNot(contains('bool:isReacting:true')));
    await _tapControl(tester, find.bySemanticsLabel('Vehicle Action'));
    expect(dumpTruck.calls, contains('bool:isTipping:true'));
    expect(crane.calls, isNot(contains('bool:isReacting:true')));

    await _tapControl(tester, find.bySemanticsLabel('Crane'));
    await _tapControl(tester, find.bySemanticsLabel('Vehicle Action'));
    expect(game.controller.craneStackHeight, equals(1));
    expect(crane.calls, contains('bool:isReacting:true'));
    expect(crane.calls, contains('number:stackHeight:1.0'));

    await _tapControl(tester, find.bySemanticsLabel('Excavator'));
    expect(
      crane.calls,
      containsAllInOrder(['bool:isReacting:true', 'bool:isReacting:false']),
    );
    expect(
      crane.calls,
      containsAllInOrder(['number:stackHeight:1.0', 'number:stackHeight:0.0']),
    );
  });

  testWidgets(
    'a Rive excavator bounces and scoops once per scoop without Flame effects',
    (tester) async {
      final audio = _FakeAudioPort();
      final clock = _FakeClock(DateTime(2026, 12, 7, 10, 0));
      final rive = FakeRiveActorPort();
      final game = await _enterDigSite(
        tester,
        audio: audio,
        clock: clock,
        riveActors: rive,
      );
      await _settleRiveSwap(tester, game);
      final excavator = _bindingFor(rive, RiveActorContracts.excavator);

      await _tapControl(tester, find.bySemanticsLabel('Vehicle Action'));
      expect(game.controller.dirtMounds.every((m) => m.isActive), isTrue);
      expect(audio.played.last.cue, equals(SoundCue.excavatorScoop));
      expect(_countOf(excavator, 'fire:bounce'), equals(1));
      expect(_countOf(excavator, 'fire:scoop'), equals(1));
      _expectNoFlameEffects(game);

      final driveLeft = await tester.startGesture(
        tester.getCenter(find.bySemanticsLabel('Drive Left')),
      );
      for (var i = 0; i < 18; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      await driveLeft.up();
      await tester.pump(const Duration(milliseconds: 50));

      await _tapControl(tester, find.bySemanticsLabel('Vehicle Action'));
      expect(game.controller.dirtMounds[0].isActive, isFalse);
      expect(_countOf(excavator, 'fire:bounce'), equals(2));
      expect(_countOf(excavator, 'fire:scoop'), equals(2));
      _expectNoFlameEffects(game);
    },
  );

  testWidgets('only the active Rive vehicle gets bounce and scoop triggers', (
    tester,
  ) async {
    final audio = _FakeAudioPort();
    final clock = _FakeClock(DateTime(2026, 12, 7, 10, 0));
    final rive = FakeRiveActorPort();
    final game = await _enterDigSite(
      tester,
      audio: audio,
      clock: clock,
      riveActors: rive,
    );
    await _settleRiveSwap(tester, game);

    const vehicles = [
      ('Crane', RiveActorContracts.crane),
      ('Dump Truck', RiveActorContracts.dumpTruck),
      ('Excavator', RiveActorContracts.excavator),
    ];
    for (final (label, contract) in vehicles) {
      await _tapControl(tester, find.bySemanticsLabel(label));
      for (final binding in rive.bindings) {
        binding.calls.clear();
      }

      await _tapControl(tester, find.bySemanticsLabel('Vehicle Action'));

      for (final binding in rive.bindings) {
        final isActive = binding.contract == contract;
        final isActiveExcavator =
            isActive && contract == RiveActorContracts.excavator;
        final reason = '$label action on ${binding.contract.artboard}';
        expect(
          _countOf(binding, 'fire:bounce'),
          equals(isActive ? 1 : 0),
          reason: reason,
        );
        expect(
          _countOf(binding, 'fire:scoop'),
          equals(isActiveExcavator ? 1 : 0),
          reason: reason,
        );
      }
    }
  });

  testWidgets('switching vehicles mid-scoop leaves both Toys upright', (
    tester,
  ) async {
    final audio = _FakeAudioPort();
    final clock = _FakeClock(DateTime(2026, 12, 7, 10, 0));
    final game = await _enterDigSite(tester, audio: audio, clock: clock);
    final excavator = game.vehicleComponent.activeToy;

    await _tapControl(tester, find.bySemanticsLabel('Vehicle Action'));
    await _tapControl(tester, find.bySemanticsLabel('Dump Truck'));
    expect(excavator.children.whereType<RotateEffect>(), isNotEmpty);
    expect(excavator.angle, isNot(equals(0)));
    final dumpTruck = game.vehicleComponent.activeToy;
    expect(dumpTruck, isA<DumpTruckToy>());
    expect(dumpTruck.angle, equals(0));
    expect(dumpTruck.scale.x, equals(1));
    expect(game.vehicleComponent.angle, equals(0));
    expect(game.vehicleComponent.scale.x, equals(1));

    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    await _tapControl(tester, find.bySemanticsLabel('Excavator'));
    expect(game.vehicleComponent.activeToy, same(excavator));
    expect(excavator.angle, closeTo(0, 1e-6));
    expect(excavator.scale.x, closeTo(1, 1e-6));
  });

  testWidgets('the Action button turns red when a dump or smash is next', (
    tester,
  ) async {
    Future<(Color?, Color?)> colorsFor(
      ConstructionVehicle vehicle, {
      bool isDumpTruckLoaded = false,
      int craneStackHeight = 0,
    }) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Center(
            child: VehicleActionButton(
              vehicle: vehicle,
              isDumpTruckLoaded: isDumpTruckLoaded,
              craneStackHeight: craneStackHeight,
              compact: false,
              onTriggered: () {},
            ),
          ),
        ),
      );
      final button = find.byType(VehicleActionButton);
      final face = tester.widget<DecoratedBox>(
        find.descendant(of: button, matching: find.byType(DecoratedBox)),
      );
      final icon = tester.widget<Icon>(
        find.descendant(of: button, matching: find.byType(Icon)),
      );
      return ((face.decoration as BoxDecoration).color, icon.color);
    }

    const ochre = (StorybookPalette.marigoldOchre, StorybookPalette.deepWalnut);
    const sky = (StorybookPalette.skyWatercolor, StorybookPalette.deepWalnut);
    const red = (StorybookPalette.terracottaRed, StorybookPalette.paperCream);

    expect(await colorsFor(ConstructionVehicle.excavator), equals(ochre));
    expect(await colorsFor(ConstructionVehicle.dumpTruck), equals(ochre));
    expect(
      await colorsFor(ConstructionVehicle.dumpTruck, isDumpTruckLoaded: true),
      equals(red),
    );
    expect(await colorsFor(ConstructionVehicle.crane), equals(sky));
    expect(
      await colorsFor(ConstructionVehicle.crane, craneStackHeight: 4),
      equals(red),
    );
  });

  testWidgets('switching vehicles keeps every Rive slot alive', (tester) async {
    final audio = _FakeAudioPort();
    final clock = _FakeClock(DateTime(2026, 12, 7, 10, 0));
    final rive = FakeRiveActorPort();
    final game = await _enterDigSite(
      tester,
      audio: audio,
      clock: clock,
      riveActors: rive,
    );
    await _settleRiveSwap(tester, game);

    for (final label in ['Dump Truck', 'Crane', 'Excavator', 'Crane']) {
      await _tapControl(tester, find.bySemanticsLabel(label));

      expect(_slotsOf(game), hasLength(3), reason: label);
      for (final slot in _slotsOf(game)) {
        expect(slot.isMounted, isTrue, reason: label);
        expect(slot.isShowingRive, isTrue, reason: label);
      }
      expect(rive.bindings, hasLength(3), reason: label);
      for (final binding in rive.bindings) {
        expect(binding.disposeCount, equals(0), reason: label);
      }
    }
  });

  testWidgets('leaving Dig Site disposes every Rive slot', (tester) async {
    final audio = _FakeAudioPort();
    final clock = _FakeClock(DateTime(2026, 12, 7, 10, 0));
    final rive = FakeRiveActorPort();
    final game = await _enterDigSite(
      tester,
      audio: audio,
      clock: clock,
      riveActors: rive,
    );
    await _settleRiveSwap(tester, game);
    expect(rive.bindings, hasLength(3));
    for (final binding in rive.bindings) {
      expect(binding.disposeCount, equals(0));
    }

    await tapHomeToReturn(tester);
    await pumpStorybookFade(tester);

    expect(find.byType(DigSiteStage), findsNothing);
    expect(rive.bindings, hasLength(3));
    for (final binding in rive.bindings) {
      expect(binding.disposeCount, equals(1));
    }
  });

  testWidgets(
    'Dig Site layers stack backdrop, sway, dust, night sky, atmosphere, then Toys',
    (tester) async {
      final game = await _enterDigSite(
        tester,
        audio: _FakeAudioPort(),
        clock: _FakeClock(DateTime(2026, 12, 7, 10, 0)),
      );
      await tester.runAsync(() => game.preloadSprites());
      await tester.pump();

      final layers = game.world.children.toList();
      expect(layers, [
        isA<DigSiteBackdrop>(),
        for (var i = 0; i < digSiteCloudLayers.length + 1; i++)
          isA<AmbientSwayComponent>(),
        isA<AmbientDustComponent>(),
        isA<NightSkyComponent>(),
        isA<SleepAtmosphereComponent>(),
        isA<DirtMoundComponent>(),
        isA<DirtMoundComponent>(),
        isA<ConstructionVehicleComponent>(),
        isA<CraneBlockStackComponent>(),
      ]);
      expect(
        [
          for (final layer in layers.whereType<AmbientSwayComponent>())
            layer.imageFile,
        ],
        equals([
          for (final _ in digSiteCloudLayers) WorldAssets.digSiteCloud,
          WorldAssets.digSiteTree,
        ]),
      );
    },
  );

  testWidgets('Dig Site clouds drift and its tree rocks from the trunk', (
    tester,
  ) async {
    final game = await _enterDigSite(
      tester,
      audio: _FakeAudioPort(),
      clock: _FakeClock(DateTime(2026, 12, 7, 10, 0)),
    );
    final layers =
        game.world.children.whereType<AmbientSwayComponent>().toList();
    final clouds = layers.take(3).toList();
    final tree = layers.last;

    expect(clouds.map((cloud) => cloud.drawWidth), equals([260, 200, 150]));
    for (final cloud in clouds) {
      expect(cloud.driftPixels, equals(12));
      expect(cloud.swayRadians, equals(0));
      expect(cloud.period, inInclusiveRange(10, 14));
      expect(cloud.position.y, inInclusiveRange(240, 420));
      expect(cloud.tint, equals(digSiteNightTint));
    }

    const trunkBase = Offset(940, 699);
    expect(tree.drawWidth, equals(300));
    expect(tree.driftPixels, equals(0));
    expect(tree.swayRadians, closeTo(0.0105, 0.0001));
    expect(tree.period, equals(7));
    expect(tree.tint, equals(digSiteNightTint));
    expect(tree.position.x + tree.pivot.dx, equals(trunkBase.dx));
    expect(tree.position.y + tree.pivot.dy, equals(trunkBase.dy));
  });

  testWidgets('smashing the Crane blocks bursts in the block colours', (
    tester,
  ) async {
    final game = await _enterDigSite(
      tester,
      audio: _FakeAudioPort(),
      clock: _FakeClock(DateTime(2026, 12, 7, 10, 0)),
    );
    await _tapControl(tester, find.bySemanticsLabel('Crane'));
    await _tapControl(tester, find.bySemanticsLabel('Vehicle Action'));
    await tester.tapAt(game.controller.craneStackPosition!);
    await tester.pump(const Duration(milliseconds: 50));
    expect(game.controller.craneStackHeight, equals(0));

    final bursts = game.world.children.whereType<ParticleSystemComponent>();
    final colors = <Color>{};
    for (final burst in bursts) {
      final dots = (burst.particle! as ComposedParticle).children;
      for (final dot in dots.cast<AcceleratedParticle>()) {
        colors.add((dot.child as CircleParticle).paint.color);
      }
    }
    for (final expected in const [
      Color(0xFFD9533F),
      Color(0xFF9BC8DE),
      Color(0xFF7BA674),
      Color(0xFFE9B44C),
    ]) {
      expect(colors, contains(isSameColorAs(expected)));
    }
  });

  testWidgets('Dig Site eases into Wind-Down and back out', (tester) async {
    final clock = _FakeClock(DateTime(2026, 12, 7, 19, 30));
    final game = await _enterDigSite(
      tester,
      audio: _FakeAudioPort(),
      clock: clock,
    );

    void expectEveryLayerReadsTheFade() {
      final night = game.fade.nightness;
      final layers = game.world.children;
      final nightSky = layers.whereType<NightSkyComponent>().single;
      final atmosphere = layers.whereType<SleepAtmosphereComponent>().single;
      final dust = layers.whereType<AmbientDustComponent>().single;
      final backdrop = layers.whereType<DigSiteBackdrop>().single;
      final toys = game.vehicleComponent.spriteLayers
          .whereType<VehicleToyComponent>()
          .toList();
      expect(nightSky.opacity!(), equals(night));
      expect(nightSky.isVisible(), isTrue);
      expect(atmosphere.level(), equals(night));
      expect(dust.level(), equals(1 - night));
      expect(backdrop.nightness(), equals(night));
      for (final layer in layers.whereType<AmbientSwayComponent>()) {
        expect(layer.nightness(), equals(night), reason: layer.imageFile);
      }
      expect(toys, hasLength(3));
      for (final toy in toys) {
        expect(toy.nightness(), equals(night), reason: toy.vehicle.name);
      }
      for (final mound in layers.whereType<DirtMoundComponent>()) {
        expect(mound.nightness(), equals(night));
      }
      expect(game.blockStackComponent.nightness(), equals(night));
    }

    expect(game.fade.nightness, equals(0));
    expectEveryLayerReadsTheFade();

    await _setWindDown(tester, clock, asleep: true);
    await _pumpSeconds(tester, 1.25);
    expect(game.fade.nightness, inExclusiveRange(0, 1));
    expectEveryLayerReadsTheFade();

    await _pumpSeconds(tester, 3);
    expect(game.fade.nightness, equals(1));
    expectEveryLayerReadsTheFade();

    await _setWindDown(tester, clock, asleep: false);
    await _pumpSeconds(tester, 1.25);
    expect(game.fade.nightness, inExclusiveRange(0, 1));
    expectEveryLayerReadsTheFade();

    await _pumpSeconds(tester, 3);
    expect(game.fade.nightness, equals(0));
  });

  testWidgets('a Dig Site opened during Wind-Down is fully night', (
    tester,
  ) async {
    final clock = _FakeClock(DateTime(2026, 12, 7, 19, 30));
    await tester.binding.setSurfaceSize(const Size(1366, 1024));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      PlayboxApp(
        audio: _FakeAudioPort(),
        clock: clock,
        settings: InMemorySettingsStore(),
      ),
    );
    await tester.pump();
    await _setWindDown(tester, clock, asleep: true);

    final game = await _openDigSite(tester);

    expect(game.controller.isSleeping, isTrue);
    expect(game.fade.nightness, equals(1));
  });

  testWidgets('Dig Site stars and moon sit inside the open sky', (
    tester,
  ) async {
    final game = await _enterDigSite(
      tester,
      audio: _FakeAudioPort(),
      clock: _FakeClock(DateTime(2026, 12, 7, 10, 0)),
    );
    final layers = game.world.children;
    final nightSky = layers.whereType<NightSkyComponent>().single;
    final atmosphere = layers.whereType<SleepAtmosphereComponent>().single;

    void expectInOpenSky(Rect bounds, String name) {
      expect(
        digSiteOpenSky.contains(bounds.topLeft) &&
            digSiteOpenSky.contains(bounds.bottomRight),
        isTrue,
        reason: '$name at $bounds leaves the open sky',
      );
    }

    expect(nightSky.starCenters, hasLength(10));
    for (var i = 0; i < nightSky.starCenters.length; i++) {
      final star = Rect.fromCircle(
        center: nightSky.starCenters[i],
        radius: nightSky.starRadii[i],
      );
      expectInOpenSky(star, 'star $i');
    }
    final moon = Rect.fromCircle(
      center: nightSky.moonCenterPixels,
      radius: nightSky.moonRadius,
    );
    expectInOpenSky(moon, 'moon');
    expect(atmosphere.starlightBounds, hasLength(6));
    for (final glint in atmosphere.starlightBounds) {
      expectInOpenSky(glint, 'starlight');
    }
  });

  testWidgets('the Crane block pad meets the underside of the lowest block', (
    tester,
  ) async {
    final game = await _enterDigSite(
      tester,
      audio: _FakeAudioPort(),
      clock: _FakeClock(DateTime(2026, 12, 7, 10, 0)),
    );
    await tester.runAsync(() => game.preloadSprites());
    await _tapControl(tester, find.bySemanticsLabel('Crane'));
    await _tapControl(tester, find.bySemanticsLabel('Vehicle Action'));
    final stack = game.blockStackComponent;
    expect(stack.hasSprite, isTrue);
    const blockLeftEdge = 9.0;
    const blockUnderside = 143.0;

    final pixels = await tester.runAsync(
      () => rasterize(
        (canvas) {
          canvas.clipRect(Rect.fromLTWH(0, 0, blockLeftEdge, stack.size.y));
          stack.render(canvas);
        },
        width: stack.size.x.toInt(),
        height: stack.size.y.toInt(),
      ),
    );
    final padBesideTheBlock = litBounds(pixels!, stack.size.x.toInt());

    expect(padBesideTheBlock.top, closeTo(blockUnderside, 1));
    expect(padBesideTheBlock.bottom, lessThanOrEqualTo(stack.size.y));
  });

  testWidgets('a scooped mound and the stacked blocks dim with the fade', (
    tester,
  ) async {
    final game = await _enterDigSite(
      tester,
      audio: _FakeAudioPort(),
      clock: _FakeClock(DateTime(2026, 12, 7, 10, 0)),
    );
    final controller = game.controller;
    var night = 0.0;
    final mound = DirtMoundComponent(
      moundIndex: 0,
      controller: controller,
      nightness: () => night,
    );
    final stack = CraneBlockStackComponent(
      controller: controller,
      nightness: () => night,
    );
    final driveLeft = await tester.startGesture(
      tester.getCenter(find.bySemanticsLabel('Drive Left')),
    );
    await _pumpSeconds(tester, 0.9);
    await driveLeft.up();
    await _tapControl(tester, find.bySemanticsLabel('Vehicle Action'));
    expect(controller.dirtMounds[0].isActive, isFalse);
    await _tapControl(tester, find.bySemanticsLabel('Crane'));
    await _tapControl(tester, find.bySemanticsLabel('Vehicle Action'));
    expect(controller.craneStackHeight, equals(1));

    Future<Color> drawnAt(PositionComponent component, Offset point) async {
      final width = component.size.x.toInt();
      final pixels = await tester.runAsync(
        () => rasterize(
          component.render,
          width: width,
          height: component.size.y.toInt(),
        ),
      );
      return pixelAt(pixels!, width, point);
    }

    const pit = Offset(95, 104);
    const pebble = Offset(61, 92);
    const lowestBlock = Offset(52, 128);
    const lowestBlockOutline = Offset(52, 113);
    for (night in [0.0, 0.5, 1.0]) {
      expect(
        await drawnAt(mound, pit),
        isSameColorAs(nightTintColor(const Color(0xFF9C7656), night)),
        reason: 'pit at $night',
      );
      expect(
        await drawnAt(mound, pebble),
        isSameColorAs(nightTintColor(const Color(0xFF8F6F55), night)),
        reason: 'pebble at $night',
      );
      expect(
        await drawnAt(stack, lowestBlockOutline),
        isSameColorAs(nightTintColor(const Color(0xFF5A4032), night)),
        reason: 'block outline at $night',
      );
      expect(
        await drawnAt(stack, lowestBlock),
        isSameColorAs(nightTintColor(const Color(0xFFD9533F), night)),
        reason: 'block at $night',
      );
    }
  });
}
