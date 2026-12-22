import 'dart:math' as math;

import 'package:flame/components.dart' show ParticleSystemComponent;
import 'package:flame/effects.dart';
import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:playbox/config/dev_flags.dart';
import 'package:playbox/controllers/move_and_go_controller.dart';
import 'package:playbox/controllers/parent_settings_controller.dart';
import 'package:playbox/flame/move_and_go_game.dart';
import 'package:playbox/flame/rive_actor_slot.dart';
import 'package:playbox/flame/cover_stage_camera.dart';
import 'package:playbox/flame/world_stage_primitives.dart';
import 'package:playbox/ports/audio_port.dart';
import 'package:playbox/ports/clock.dart';
import 'package:playbox/ports/rive_actor_contracts.dart';
import 'package:playbox/ports/rive_actor_port.dart';
import 'package:playbox/ports/settings_store.dart';
import 'package:playbox/ui/home_button.dart';
import 'package:playbox/ui/move_and_go_stage.dart';
import 'package:playbox/ui/paper_grain_overlay.dart';
import 'package:playbox/ui/playbox_app.dart';
import 'package:playbox/worlds/world_definition.dart';

import '../helpers/home_button.dart';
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

String _labelForDirection(MoveDirection direction) => switch (direction) {
  MoveDirection.left => 'Go Left',
  MoveDirection.right => 'Go Right',
  MoveDirection.up => 'Jump Up',
  MoveDirection.down => 'Duck Down',
};

Future<MoveAndGoGame> _enterMoveAndGo(
  WidgetTester tester, {
  required _FakeAudioPort audio,
  required _FakeClock clock,
  SettingsStore? settings,
  Size surfaceSize = const Size(1366, 1024),
}) async {
  tester.view.physicalSize = surfaceSize;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  await tester.pumpWidget(
    PlayboxApp(
      audio: audio,
      clock: clock,
      settings: settings ?? InMemorySettingsStore(),
      devFlags: DevFlags.allEnabled,
    ),
  );
  await tester.pump();

  await tester.tap(find.bySemanticsLabel('Move & Go'));
  await tester.pump();
  await tester.pump();
  await pumpStorybookFade(tester);
  await tester.pump(const Duration(milliseconds: 50));

  return tester
      .widget<GameWidget<MoveAndGoGame>>(find.byType(GameWidget<MoveAndGoGame>))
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

Future<void> _tapArrow(WidgetTester tester, MoveDirection direction) async {
  final finder = find.bySemanticsLabel(_labelForDirection(direction));
  final gesture = await tester.startGesture(tester.getCenter(finder));
  await tester.pump(const Duration(milliseconds: 20));
  await gesture.up();
  await tester.pump(const Duration(milliseconds: 50));
}

Future<void> _tapEnvironment(WidgetTester tester, String label) async {
  await tester.tap(find.bySemanticsLabel(label));
  await tester.pump();
}

Rect _environmentRect(WidgetTester tester, String label) =>
    tester.getRect(find.bySemanticsLabel(label));

Future<void> _advanceAndPump(
  WidgetTester tester,
  _FakeClock clock,
  Duration duration,
) async {
  clock.advance(duration);
  await tester.pump(const Duration(milliseconds: 50));
}

Offset _stageToScreen(WidgetTester tester, Offset virtualPoint) {
  final stageRect = tester.getRect(find.byType(MoveAndGoStage));
  return stageRect.topLeft + fromCoverStageOffset(stageRect.size, virtualPoint);
}

bool _rectIntersectsCircle(Rect rect, Offset center, double radius) {
  final nearest = Offset(
    center.dx.clamp(rect.left, rect.right),
    center.dy.clamp(rect.top, rect.bottom),
  );
  return (nearest - center).distance < radius;
}

Future<void> _visitEveryPrompt(
  WidgetTester tester,
  _FakeClock clock,
  MoveAndGoGame game,
  Future<void> Function(MoveDirection direction) visit,
) async {
  final seen = <MoveDirection>{};
  for (
    var step = 0;
    step < 80 && seen.length < MoveDirection.values.length;
    step++
  ) {
    if (game.controller.isPrompting) {
      final direction = game.controller.currentDirection;
      if (seen.add(direction)) {
        await visit(direction);
      }
      await _tapArrow(tester, direction);
    }
    await _advanceAndPump(tester, clock, MoveAndGoController.reactionDuration);
    if (game.controller.isCelebrating) {
      await _advanceAndPump(
        tester,
        clock,
        MoveAndGoController.celebrationDuration,
      );
    }
  }
  expect(seen, hasLength(MoveDirection.values.length));
}

Finder _arrowButtons() => find.byType(DirectionalArrowButton);

Rect _arrowScreenRect(
  WidgetTester tester,
  MoveDirection direction, {
  required double buttonSize,
}) {
  final stageRect = tester.getRect(find.byType(MoveAndGoStage));
  final offset = switch (direction) {
    MoveDirection.up => const Offset(0, -420),
    MoveDirection.down => const Offset(0, 260),
    MoveDirection.left => const Offset(-340, 0),
    MoveDirection.right => const Offset(340, 0),
  };
  final center =
      stageRect.topLeft +
      fromCoverStageOffset(
        stageRect.size,
        MoveAndGoController.defaultRunnerPosition + offset,
      );
  return Rect.fromCenter(center: center, width: buttonSize, height: buttonSize);
}

Future<MoveAndGoGame> _enterSeededStage(
  WidgetTester tester, {
  required _FakeAudioPort audio,
  required _FakeClock clock,
  required int seed,
}) async {
  tester.view.physicalSize = const Size(1366, 1024);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  final parentSettings = ParentSettingsController(
    settings: InMemorySettingsStore(),
    clock: clock,
  );
  addTearDown(parentSettings.dispose);

  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: MoveAndGoStage(
          world: WorldRegistry.byId(WorldId.moveAndGo),
          clock: clock,
          parentSettings: parentSettings,
          audio: audio,
          random: math.Random(seed),
        ),
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));

  return tester
      .widget<GameWidget<MoveAndGoGame>>(find.byType(GameWidget<MoveAndGoGame>))
      .game!;
}

void main() {
  testWidgets(
    'entering Move & Go renders animated runner canvas, zero Text widgets, and one giant arrow control per prompt clear of Home and Parent Gate',
    (tester) async {
      final audio = _FakeAudioPort();
      final clock = _FakeClock(DateTime(2026, 12, 7, 10, 0));

      final game = await _enterMoveAndGo(tester, audio: audio, clock: clock);

      expect(audio.played.first.cue, equals(SoundCue.moveAndGoEntry));
      expect(find.byType(MoveAndGoStage), findsOneWidget);
      expect(find.byType(Text), findsNothing);
      expect(
        game.world.children.whereType<AdventurePathBackdrop>(),
        isNotEmpty,
      );
      expect(
        game.world.children.whereType<RiveActorSlot<TrailRunnerComponent>>(),
        hasLength(1),
      );
      expect(
        game.world.children.whereType<MoveAndGoObstacleComponent>(),
        hasLength(1),
      );

      await _advanceAndPump(
        tester,
        clock,
        MoveAndGoController.initialPromptDelay,
      );
      expect(
        audio.played.last.cue,
        equals(
          MoveAndGoController.spokenCueFor(game.controller.currentDirection),
        ),
      );
      expect(audio.played.last.intensity, equals(SoundIntensity.spokenPrompt));

      final homeRect = tester.getRect(find.byType(HomeButton));
      final gateRect = tester.getRect(find.bySemanticsLabel('Parent Gate'));
      final pickerRects = [
        _environmentRect(tester, 'City Street'),
        _environmentRect(tester, 'Forest Trail'),
      ];
      for (final pickerRect in pickerRects) {
        expect(pickerRect.width, greaterThanOrEqualTo(88));
        expect(pickerRect.height, greaterThanOrEqualTo(88));
        expect(pickerRect.overlaps(homeRect), isFalse);
        expect(pickerRect.overlaps(gateRect), isFalse);
      }
      expect(pickerRects[0].overlaps(pickerRects[1]), isFalse);
      final arrowRects = <Rect>[];
      await _visitEveryPrompt(tester, clock, game, (direction) async {
        final finder = find.bySemanticsLabel(_labelForDirection(direction));
        expect(finder, findsOneWidget);
        expect(_arrowButtons(), findsOneWidget);
        final rect = tester.getRect(finder);
        expect(rect.width, greaterThanOrEqualTo(100));
        expect(rect.height, greaterThanOrEqualTo(100));
        expect(rect.overlaps(homeRect), isFalse);
        expect(rect.overlaps(gateRect), isFalse);
        for (final pickerRect in pickerRects) {
          expect(rect.overlaps(pickerRect), isFalse);
        }
        arrowRects.add(rect);
      });

      for (var i = 0; i < arrowRects.length; i++) {
        for (var j = i + 1; j < arrowRects.length; j++) {
          expect(arrowRects[i].overlaps(arrowRects[j]), isFalse);
        }
      }
    },
  );

  testWidgets(
    'Move & Go arrow buttons lay out cleanly without overlap on compact 667x375 landscape viewport',
    (tester) async {
      final audio = _FakeAudioPort();
      final clock = _FakeClock(DateTime(2026, 12, 7, 10, 0));

      final game = await _enterMoveAndGo(
        tester,
        audio: audio,
        clock: clock,
        surfaceSize: const Size(667, 375),
      );

      expect(tester.takeException(), isNull);
      expect(find.byType(Text), findsNothing);

      final homeRect = tester.getRect(find.byType(HomeButton));
      final gateRect = tester.getRect(find.bySemanticsLabel('Parent Gate'));
      final pickerRects = [
        _environmentRect(tester, 'City Street'),
        _environmentRect(tester, 'Forest Trail'),
      ];
      for (final pickerRect in pickerRects) {
        expect(pickerRect.right, lessThanOrEqualTo(667));
        expect(pickerRect.bottom, lessThanOrEqualTo(375));
        expect(pickerRect.overlaps(homeRect), isFalse);
        expect(pickerRect.overlaps(gateRect), isFalse);
      }
      expect(pickerRects[0].overlaps(pickerRects[1]), isFalse);
      final arrowRects = <Rect>[];

      await _visitEveryPrompt(tester, clock, game, (direction) async {
        final rect = tester.getRect(
          find.bySemanticsLabel(_labelForDirection(direction)),
        );
        for (final pickerRect in pickerRects) {
          expect(rect.overlaps(pickerRect), isFalse);
        }
        expect(rect.left, greaterThanOrEqualTo(0));
        expect(rect.top, greaterThanOrEqualTo(0));
        expect(rect.right, lessThanOrEqualTo(667));
        expect(rect.bottom, lessThanOrEqualTo(375));
        expect(rect.overlaps(homeRect), isFalse);
        expect(rect.overlaps(gateRect), isFalse);
        arrowRects.add(rect);
      });

      for (var i = 0; i < arrowRects.length; i++) {
        for (var j = i + 1; j < arrowRects.length; j++) {
          expect(arrowRects[i].overlaps(arrowRects[j]), isFalse);
        }
      }
    },
  );

  final arrowLayoutSizes = ValueVariant<Size>({
    const Size(1366, 1024),
    const Size(1194, 834),
    const Size(667, 375),
  });

  testWidgets('arrows sit around the runner on iPad, 11-inch and compact', (
    tester,
  ) async {
    final screen = arrowLayoutSizes.currentValue!;
    final audio = _FakeAudioPort();
    final clock = _FakeClock(DateTime(2026, 12, 7, 10, 0));
    final game = await _enterMoveAndGo(
      tester,
      audio: audio,
      clock: clock,
      surfaceSize: screen,
    );

    final runnerCentre = _stageToScreen(
      tester,
      MoveAndGoController.defaultRunnerPosition,
    );
    final stageSize = tester.getSize(find.byType(MoveAndGoStage));
    final runnerHitRadius =
        MoveAndGoController.runnerHitRadius * coverStageZoom(stageSize);
    final horizonY = _stageToScreen(
      tester,
      Offset(0, worldStageVirtualHeight * 0.36),
    ).dy;

    final rects = <MoveDirection, Rect>{};
    await _visitEveryPrompt(tester, clock, game, (direction) async {
      rects[direction] = tester.getRect(
        find.bySemanticsLabel(_labelForDirection(direction)),
      );
    });
    final up = rects[MoveDirection.up]!;
    final down = rects[MoveDirection.down]!;
    final left = rects[MoveDirection.left]!;
    final right = rects[MoveDirection.right]!;

    expect(up.bottom, lessThan(runnerCentre.dy));
    expect(up.bottom, lessThan(horizonY));
    expect(down.top, greaterThan(runnerCentre.dy));
    expect(left.center.dx, lessThan(runnerCentre.dx));
    expect(right.center.dx, greaterThan(runnerCentre.dx));
    expect(
      (left.center.dy - runnerCentre.dy).abs(),
      lessThanOrEqualTo(left.height),
    );
    expect(
      (right.center.dy - runnerCentre.dy).abs(),
      lessThanOrEqualTo(right.height),
    );

    for (final rect in [up, down, left, right]) {
      // On compact 667x375 cover zoom crops the lower stage edge, leaving less
      // than a 76px button height below the runner's hit circle.
      final hasRoomBelowRunner =
          rect != down ||
          runnerCentre.dy + runnerHitRadius + rect.height + 8 <= screen.height;
      if (hasRoomBelowRunner) {
        expect(
          _rectIntersectsCircle(rect, runnerCentre, runnerHitRadius),
          isFalse,
        );
      }
      expect(rect.left, greaterThanOrEqualTo(8));
      expect(rect.top, greaterThanOrEqualTo(8));
      expect(rect.right, lessThanOrEqualTo(screen.width - 8));
      expect(rect.bottom, lessThanOrEqualTo(screen.height - 8));
    }
  }, variant: arrowLayoutSizes);

  final safeAreaInsets = ValueVariant<FakeViewPadding>({
    const FakeViewPadding(bottom: 20),
    const FakeViewPadding(left: 44, bottom: 20),
    // Exaggerated so every edge clamp engages; real iPad insets leave headroom.
    const FakeViewPadding(left: 270, top: 120, right: 270, bottom: 60),
  });

  testWidgets('arrows stay inside the iPad landscape safe area', (
    tester,
  ) async {
    final padding = safeAreaInsets.currentValue!;
    const screen = Size(1194, 834);
    final audio = _FakeAudioPort();
    final clock = _FakeClock(DateTime(2026, 12, 7, 10, 0));
    final game = await _enterMoveAndGo(
      tester,
      audio: audio,
      clock: clock,
      surfaceSize: screen,
    );
    tester.view.padding = padding;
    addTearDown(tester.view.resetPadding);
    await tester.pump();

    for (final label in ['City Street', 'Forest Trail']) {
      final rect = _environmentRect(tester, label);
      expect(rect.top, greaterThanOrEqualTo(padding.top + 8));
      expect(rect.right, lessThanOrEqualTo(screen.width - padding.right - 8));
      expect(rect.bottom, lessThanOrEqualTo(screen.height - padding.bottom));
    }

    await _visitEveryPrompt(tester, clock, game, (direction) async {
      final rect = tester.getRect(
        find.bySemanticsLabel(_labelForDirection(direction)),
      );
      expect(rect.left, greaterThanOrEqualTo(padding.left + 8));
      expect(rect.top, greaterThanOrEqualTo(padding.top + 8));
      expect(rect.right, lessThanOrEqualTo(screen.width - padding.right - 8));
      expect(
        rect.bottom,
        lessThanOrEqualTo(screen.height - padding.bottom - 8),
      );
    });
  }, variant: safeAreaInsets);

  testWidgets('tap on runner centre reaches tapRunner, not an arrow', (
    tester,
  ) async {
    final audio = _FakeAudioPort();
    final clock = _FakeClock(DateTime(2026, 12, 7, 10, 0));
    final game = await _enterMoveAndGo(tester, audio: audio, clock: clock);

    await _advanceAndPump(
      tester,
      clock,
      MoveAndGoController.initialPromptDelay,
    );
    audio.played.clear();
    final pulseBefore = game.controller.promptPulseVersion;

    await tester.tapAt(
      _stageToScreen(tester, MoveAndGoController.defaultRunnerPosition),
    );
    await tester.pump(const Duration(milliseconds: 50));

    expect(game.controller.promptPulseVersion, greaterThan(pulseBefore));
    expect(
      audio.played.single.cue,
      equals(
        MoveAndGoController.spokenCueFor(game.controller.currentDirection),
      ),
    );
  });

  testWidgets(
    'only the prompted arrow exists and arrows that are not shown ignore taps',
    (tester) async {
      final audio = _FakeAudioPort();
      final clock = _FakeClock(DateTime(2026, 12, 7, 10, 0));
      final game = await _enterMoveAndGo(tester, audio: audio, clock: clock);

      await _advanceAndPump(
        tester,
        clock,
        MoveAndGoController.initialPromptDelay,
      );

      final target = game.controller.currentDirection;
      expect(_arrowButtons(), findsOneWidget);
      expect(find.bySemanticsLabel(_labelForDirection(target)), findsOneWidget);
      expect(
        tester.widget<DirectionalArrowButton>(_arrowButtons()).isPrompted,
        isTrue,
      );

      final buttonSize = tester.getSize(_arrowButtons()).width;
      final stageRect = tester.getRect(find.byType(MoveAndGoStage));
      final visibleRect = tester.getRect(_arrowButtons());
      for (final direction in MoveDirection.values.where((d) => d != target)) {
        audio.played.clear();
        final pulseBefore = game.controller.promptPulseVersion;
        final hiddenSpot = _arrowScreenRect(
          tester,
          direction,
          buttonSize: buttonSize,
        ).center;
        expect(stageRect.contains(hiddenSpot), isTrue);
        expect(visibleRect.contains(hiddenSpot), isFalse);
        final gesture = await tester.startGesture(hiddenSpot);
        await tester.pump(const Duration(milliseconds: 20));
        await gesture.up();
        await tester.pump(const Duration(milliseconds: 50));

        expect(game.controller.promptPulseVersion, equals(pulseBefore));
        expect(
          audio.played.where((e) => e.cue == SoundCue.moveGentleWiggle),
          isEmpty,
        );
        expect(game.controller.currentDirection, equals(target));
        expect(game.controller.isPrompting, isTrue);
      }

      await _tapArrow(tester, target);
      expect(game.controller.isReacting, isTrue);
      expect(_arrowButtons(), findsNothing);

      await _advanceAndPump(
        tester,
        clock,
        MoveAndGoController.reactionDuration,
      );
      expect(game.controller.isPrompting, isTrue);
      expect(_arrowButtons(), findsOneWidget);
      expect(
        find.bySemanticsLabel(
          _labelForDirection(game.controller.currentDirection),
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets('a freshly shown arrow starts glowing immediately', (
    tester,
  ) async {
    final audio = _FakeAudioPort();
    final clock = _FakeClock(DateTime(2026, 12, 7, 10, 0));
    final game = await _enterMoveAndGo(tester, audio: audio, clock: clock);

    await _tapArrow(tester, game.controller.currentDirection);
    await _advanceAndPump(tester, clock, MoveAndGoController.reactionDuration);
    expect(_arrowButtons(), findsOneWidget);

    final scale = find.descendant(
      of: _arrowButtons(),
      matching: find.byType(Transform),
    );
    final scaleBefore = tester.widget<Transform>(scale.first).transform;
    await tester.pump(const Duration(milliseconds: 350));
    final scaleAfter = tester.widget<Transform>(scale.first).transform;

    expect(scaleAfter.getMaxScaleOnAxis(), greaterThan(1.0));
    expect(scaleAfter, isNot(equals(scaleBefore)));
  });

  testWidgets(
    'a finger on the arrow presses even with a palm already resting on its spot',
    (tester) async {
      final audio = _FakeAudioPort();
      final clock = _FakeClock(DateTime(2026, 12, 7, 10, 0));
      final game = await _enterSeededStage(
        tester,
        audio: audio,
        clock: clock,
        seed: 7,
      );

      await _advanceAndPump(
        tester,
        clock,
        MoveAndGoController.initialPromptDelay,
      );
      if (game.controller.currentDirection == MoveDirection.down) {
        await _tapArrow(tester, MoveDirection.down);
        await _advanceAndPump(
          tester,
          clock,
          MoveAndGoController.reactionDuration,
        );
      }
      expect(game.controller.isPrompting, isTrue);
      expect(game.controller.currentDirection, isNot(MoveDirection.down));

      final duckDownSpot = _arrowScreenRect(
        tester,
        MoveDirection.down,
        buttonSize: 124,
      ).center;
      final palm = await tester.startGesture(duckDownSpot);
      await tester.pump(const Duration(milliseconds: 20));
      expect(game.controller.isReacting, isFalse);
      expect(
        audio.played.any((e) => e.cue == SoundCue.moveStepReward),
        isFalse,
      );

      var prompts = 0;
      while (!(game.controller.isPrompting &&
          game.controller.currentDirection == MoveDirection.down)) {
        expect(++prompts, lessThanOrEqualTo(20), reason: 'Down never came');
        if (game.controller.isPrompting) {
          await _tapArrow(tester, game.controller.currentDirection);
        }
        await _advanceAndPump(
          tester,
          clock,
          MoveAndGoController.reactionDuration,
        );
        if (game.controller.isCelebrating) {
          await _advanceAndPump(
            tester,
            clock,
            MoveAndGoController.celebrationDuration,
          );
        }
      }
      expect(game.controller.isReacting, isFalse);

      audio.played.clear();
      final secondFinger = await tester.startGesture(duckDownSpot);
      await tester.pump(const Duration(milliseconds: 20));

      expect(game.controller.isReacting, isTrue);
      expect(audio.played.last.cue, equals(SoundCue.moveStepReward));

      await secondFinger.up();
      await palm.up();
      await tester.pump();
    },
  );

  testWidgets('prompt cue spawns no burst particles', (tester) async {
    final audio = _FakeAudioPort();
    final clock = _FakeClock(DateTime(2026, 12, 7, 10, 0));
    final game = await _enterMoveAndGo(tester, audio: audio, clock: clock);

    final particlesBefore = game.world.children
        .whereType<ParticleSystemComponent>()
        .length;
    final runnerEffectsBefore = game.runnerComponent.children
        .whereType<ScaleEffect>()
        .length;
    expect(particlesBefore, isZero);
    expect(runnerEffectsBefore, isZero);

    await _advanceAndPump(
      tester,
      clock,
      MoveAndGoController.initialPromptDelay,
    );
    expect(
      audio.played.last.cue,
      equals(
        MoveAndGoController.spokenCueFor(game.controller.currentDirection),
      ),
    );
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pump(const Duration(milliseconds: 50));

    expect(
      game.world.children.whereType<ParticleSystemComponent>(),
      hasLength(particlesBefore),
    );
    expect(
      game.runnerComponent.children.whereType<ScaleEffect>(),
      hasLength(runnerEffectsBefore),
    );

    final pulseBeforeNudge = game.controller.promptPulseVersion;
    await _advanceAndPump(
      tester,
      clock,
      MoveAndGoController.idleRepeatInterval,
    );
    expect(game.controller.promptPulseVersion, greaterThan(pulseBeforeNudge));
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pump(const Duration(milliseconds: 50));

    expect(
      game.world.children.whereType<ParticleSystemComponent>(),
      hasLength(particlesBefore),
    );
    expect(
      game.runnerComponent.children.whereType<ScaleEffect>(),
      hasLength(runnerEffectsBefore),
    );
  });

  testWidgets(
    'matching arrow presses, 5-prompt directional action then rainbow celebration, idle repeat, and direct runner tap work end to end',
    (tester) async {
      final audio = _FakeAudioPort();
      final clock = _FakeClock(DateTime(2026, 12, 7, 10, 0));
      final game = await _enterMoveAndGo(tester, audio: audio, clock: clock);

      await _advanceAndPump(
        tester,
        clock,
        MoveAndGoController.initialPromptDelay,
      );
      audio.played.clear();

      final initialTarget = game.controller.currentDirection;

      await _advanceAndPump(
        tester,
        clock,
        MoveAndGoController.idleRepeatInterval,
      );
      expect(
        audio.played.last.cue,
        equals(MoveAndGoController.spokenCueFor(initialTarget)),
      );
      expect(audio.played.last.intensity, equals(SoundIntensity.spokenPrompt));

      audio.played.clear();
      await tester.tapAt(game.controller.runnerPosition);
      await tester.pump(const Duration(milliseconds: 50));
      expect(
        audio.played.single.cue,
        equals(MoveAndGoController.spokenCueFor(initialTarget)),
      );
      expect(
        game.runnerComponent.children.whereType<ScaleEffect>(),
        isNotEmpty,
      );

      for (var step = 1; step <= 4; step++) {
        audio.played.clear();
        final target = game.controller.currentDirection;
        await _tapArrow(tester, target);
        expect(game.controller.isReacting, isTrue);
        expect(audio.played.last.cue, equals(SoundCue.moveStepReward));
        expect(
          game.world.children.whereType<ParticleSystemComponent>(),
          isNotEmpty,
        );

        await _advanceAndPump(
          tester,
          clock,
          MoveAndGoController.reactionDuration,
        );
        expect(game.controller.isPrompting, isTrue);
        expect(game.controller.currentDirection, isNot(equals(target)));
      }

      audio.played.clear();
      final fifthDirection = game.controller.currentDirection;
      await _tapArrow(tester, fifthDirection);
      expect(game.controller.isReacting, isTrue);
      expect(game.controller.isCelebrating, isFalse);
      expect(
        game.controller.runnerPose,
        equals(switch (fifthDirection) {
          MoveDirection.left => RunnerPose.dodgeLeft,
          MoveDirection.right => RunnerPose.dodgeRight,
          MoveDirection.up => RunnerPose.jumpUp,
          MoveDirection.down => RunnerPose.duckDown,
        }),
      );
      expect(audio.played.map((e) => e.cue), equals([SoundCue.moveStepReward]));

      audio.played.clear();
      await _advanceAndPump(
        tester,
        clock,
        MoveAndGoController.reactionDuration,
      );
      expect(game.controller.isCelebrating, isTrue);
      expect(game.controller.runnerPose, equals(RunnerPose.celebrateDance));
      expect(
        audio.played.map((e) => e.cue),
        equals([SoundCue.celebrationFanfare, praiseCues.first]),
      );

      await _advanceAndPump(
        tester,
        clock,
        MoveAndGoController.celebrationDuration,
      );
      expect(game.controller.isPrompting, isTrue);
      expect(game.controller.completedStreak, equals(0));
    },
  );

  testWidgets(
    'resting a palm elsewhere on the canvas does not block tapping a directional arrow button or runner',
    (tester) async {
      final audio = _FakeAudioPort();
      final clock = _FakeClock(DateTime(2026, 12, 7, 10, 0));
      final game = await _enterMoveAndGo(tester, audio: audio, clock: clock);

      await _advanceAndPump(
        tester,
        clock,
        MoveAndGoController.initialPromptDelay,
      );
      audio.played.clear();

      final restingPalm = await tester.startGesture(const Offset(340, 260));
      await tester.pump(const Duration(milliseconds: 20));

      final target = game.controller.currentDirection;
      final secondFinger = await tester.startGesture(
        tester.getCenter(find.bySemanticsLabel(_labelForDirection(target))),
      );
      await tester.pump(const Duration(milliseconds: 20));
      await secondFinger.up();
      await tester.pump(const Duration(milliseconds: 50));

      expect(game.controller.isReacting, isTrue);
      expect(audio.played.last.cue, equals(SoundCue.moveStepReward));

      await _advanceAndPump(
        tester,
        clock,
        MoveAndGoController.reactionDuration,
      );
      audio.played.clear();

      final runnerTap = await tester.startGesture(
        game.controller.runnerPosition,
      );
      await tester.pump(const Duration(milliseconds: 20));
      await runnerTap.up();
      await tester.pump(const Duration(milliseconds: 50));

      expect(
        audio.played.single.cue,
        equals(
          MoveAndGoController.spokenCueFor(game.controller.currentDirection),
        ),
      );

      await restingPalm.up();
      await tester.pump();
    },
  );

  testWidgets(
    'Quiet Mode softens spoken Prompts, silences celebration fanfare, disables idle nudges, and preserves runner tap replay',
    (tester) async {
      final audio = _FakeAudioPort();
      final clock = _FakeClock(DateTime(2026, 12, 7, 10, 0));
      final game = await _enterMoveAndGo(tester, audio: audio, clock: clock);

      await _advanceAndPump(
        tester,
        clock,
        MoveAndGoController.initialPromptDelay,
      );

      await _holdAndAdvance(
        tester,
        clock,
        find.bySemanticsLabel('Parent Gate'),
        const Duration(seconds: 3),
      );
      expect(find.text('Parent Corner'), findsOneWidget);

      await tester.tap(find.text('Quiet Mode'));
      await tester.pump();
      await tester.tap(find.byTooltip('Close Parent Corner'));
      await tester.pump();

      // Start a fresh Prompt in Quiet Mode so we test mid-approach nudge suppression cleanly.
      await _tapArrow(tester, game.controller.currentDirection);
      await _advanceAndPump(
        tester,
        clock,
        MoveAndGoController.reactionDuration,
      );

      audio.played.clear();
      await _advanceAndPump(
        tester,
        clock,
        MoveAndGoController.idleRepeatInterval,
      );
      expect(audio.played, isEmpty);

      await tester.tapAt(game.controller.runnerPosition);
      await tester.pump(const Duration(milliseconds: 50));
      expect(audio.played, hasLength(1));
      expect(audio.played.single.volume, closeTo(0.5, 0.001));

      for (var step = 1; step <= 3; step++) {
        await _tapArrow(tester, game.controller.currentDirection);
        await _advanceAndPump(
          tester,
          clock,
          MoveAndGoController.reactionDuration,
        );
      }
      audio.played.clear();
      await _tapArrow(tester, game.controller.currentDirection);
      expect(game.controller.isReacting, isTrue);
      expect(audio.played.map((e) => e.cue), equals([SoundCue.moveStepReward]));

      await _advanceAndPump(
        tester,
        clock,
        MoveAndGoController.reactionDuration,
      );
      expect(game.controller.isCelebrating, isTrue);
      expect(
        audio.played.any((e) => e.cue == SoundCue.celebrationFanfare),
        isFalse,
      );
      expect(
        audio.played.map((e) => e.cue),
        equals([SoundCue.moveStepReward, praiseCues.first]),
      );
    },
  );

  testWidgets(
    'Wind-Down hides arrow buttons, dims to starry night with yawn/chime taps, Wake Up restores controls, and 0.8s Home hold returns to Home Hub',
    (tester) async {
      final audio = _FakeAudioPort();
      final clock = _FakeClock(DateTime(2026, 12, 7, 19, 30));
      final game = await _enterMoveAndGo(tester, audio: audio, clock: clock);

      await _advanceAndPump(
        tester,
        clock,
        MoveAndGoController.initialPromptDelay,
      );
      audio.played.clear();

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

      expect(game.controller.isSleeping, isTrue);
      expect(game.controller.isPathMoving, isFalse);
      expect(game.backgroundColor(), equals(MoveAndGoGame.nightSkyColor));
      expect(find.byType(DirectionalArrowButton), findsNothing);

      audio.played.clear();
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

      audio.played.clear();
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
      expect(find.byType(DirectionalArrowButton), findsOneWidget);

      await _advanceAndPump(
        tester,
        clock,
        MoveAndGoController.initialPromptDelay,
      );
      expect(
        audio.played.last.cue,
        equals(
          MoveAndGoController.spokenCueFor(game.controller.currentDirection),
        ),
      );

      await tapHomeToReturn(tester);
      await pumpStorybookFade(tester);
      expect(find.byType(MoveAndGoStage), findsNothing);
      expect(find.bySemanticsLabel('Move & Go'), findsOneWidget);
    },
  );

  testWidgets(
    'scheduled Wind-Down countdown lets child finish the active Prompt before hiding controls and entering starry night',
    (tester) async {
      final audio = _FakeAudioPort();
      final clock = _FakeClock(DateTime(2026, 12, 7, 19, 30));
      final game = await _enterMoveAndGo(tester, audio: audio, clock: clock);

      await _advanceAndPump(
        tester,
        clock,
        MoveAndGoController.initialPromptDelay,
      );

      await _holdAndAdvance(
        tester,
        clock,
        find.bySemanticsLabel('Parent Gate'),
        const Duration(seconds: 3),
      );
      await tester.tap(find.text('10 min'));
      await tester.pump();
      await tester.tap(find.byTooltip('Close Parent Corner'));
      await tester.pump();

      // Advance to 1 second before the 10-minute Wind-Down mark, then begin a fresh Prompt.
      clock.advance(const Duration(minutes: 9, seconds: 58));
      await tester.pump(const Duration(milliseconds: 50));
      if (game.controller.isStumbled) {
        await _advanceAndPump(
          tester,
          clock,
          MoveAndGoController.stumbleRubDuration,
        );
        await _advanceAndPump(
          tester,
          clock,
          MoveAndGoController.jumpBackUpDuration,
        );
      } else {
        await _tapArrow(tester, game.controller.currentDirection);
        await _advanceAndPump(
          tester,
          clock,
          MoveAndGoController.reactionDuration,
        );
      }
      expect(game.controller.isPrompting, isTrue);

      clock.advance(const Duration(seconds: 2));
      await tester.pump(const Duration(seconds: 1));

      expect(game.controller.isWindDownPending, isTrue);
      expect(game.controller.isPrompting, isTrue);
      expect(game.controller.isSleeping, isFalse);
      expect(find.byType(DirectionalArrowButton), findsOneWidget);

      audio.played.clear();
      await _tapArrow(tester, game.controller.currentDirection);
      expect(audio.played.single.cue, equals(SoundCue.moveStepReward));

      await _advanceAndPump(
        tester,
        clock,
        MoveAndGoController.reactionDuration,
      );

      expect(game.controller.isSleeping, isTrue);
      expect(game.controller.isPathMoving, isFalse);
      expect(find.byType(DirectionalArrowButton), findsNothing);
      expect(find.bySemanticsLabel('City Street'), findsNothing);
      expect(find.bySemanticsLabel('Forest Trail'), findsNothing);
      expect(game.backgroundColor(), equals(MoveAndGoGame.nightSkyColor));
    },
  );

  testWidgets(
    'approaching obstacle scales from horizon to runner, collision stops path for head-rub & jump-back-up, and 5-prompt celebration keeps the chosen environment',
    (tester) async {
      final audio = _FakeAudioPort();
      final clock = _FakeClock(DateTime(2026, 12, 7, 10, 0));
      final game = await _enterMoveAndGo(tester, audio: audio, clock: clock);

      expect(
        game.controller.environment,
        equals(MoveAndGoEnvironment.cityStreet),
      );
      await _advanceAndPump(
        tester,
        clock,
        MoveAndGoController.initialPromptDelay,
      );

      final startY = game.obstacleComponent.currentObstacleY;
      final startScale = game.obstacleComponent.currentObstacleScale;
      final scrollBefore = game.backdrop.scrollOffset;

      // Obstacle approaches smoothly from horizon toward runner while path scrolls.
      await _advanceAndPump(tester, clock, const Duration(milliseconds: 2600));
      expect(game.obstacleComponent.currentObstacleY, greaterThan(startY));
      expect(
        game.obstacleComponent.currentObstacleScale,
        greaterThan(startScale),
      );
      expect(game.backdrop.scrollOffset, isNot(equals(scrollBefore)));

      // Let obstacle collide with runner -> path stops, fallenRubbingHead, no loudAlert.
      audio.played.clear();
      await _advanceAndPump(
        tester,
        clock,
        MoveAndGoController.obstacleApproachDuration -
            const Duration(milliseconds: 2600),
      );
      expect(game.controller.isStumbled, isTrue);
      expect(game.controller.isPathMoving, isFalse);
      expect(game.controller.runnerPose, equals(RunnerPose.fallenRubbingHead));
      expect(audio.played.last.cue, equals(SoundCue.shapeBounceBack));
      expect(
        audio.played.any((e) => e.intensity == SoundIntensity.loudAlert),
        isFalse,
      );

      // Pump additional frames while fallen: path scroll stays frozen.
      final frozenScroll = game.backdrop.scrollOffset;
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 100));
      expect(game.backdrop.scrollOffset, equals(frozenScroll));

      // Beat 2: jumpingBackUp -> then resumes running cleanly.
      await _advanceAndPump(
        tester,
        clock,
        MoveAndGoController.stumbleRubDuration,
      );
      expect(game.controller.runnerPose, equals(RunnerPose.jumpingBackUp));
      expect(audio.played.last.cue, equals(SoundCue.shapeHintPop));

      await _advanceAndPump(
        tester,
        clock,
        MoveAndGoController.jumpBackUpDuration,
      );
      expect(game.controller.isPrompting, isTrue);
      expect(game.controller.isPathMoving, isTrue);
      expect(game.controller.obstacleProgress, equals(0.0));
      await tester.pump(const Duration(milliseconds: 100));
      expect(game.backdrop.scrollOffset, isNot(equals(frozenScroll)));

      // Complete 5 Prompts + rainbow celebration -> the environment stays put.
      for (var step = 1; step <= 5; step++) {
        await _tapArrow(tester, game.controller.currentDirection);
        await _advanceAndPump(
          tester,
          clock,
          MoveAndGoController.reactionDuration,
        );
      }
      expect(game.controller.isCelebrating, isTrue);
      await _advanceAndPump(
        tester,
        clock,
        MoveAndGoController.celebrationDuration,
      );

      expect(
        game.controller.environment,
        equals(MoveAndGoEnvironment.cityStreet),
      );
      expect(game.backgroundColor(), equals(MoveAndGoGame.citySkyColor));
      expect(
        game.controller.currentObstacleKind,
        anyOf(
          equals(MoveAndGoObstacleKind.cityCar),
          equals(MoveAndGoObstacleKind.cityPerson),
          equals(MoveAndGoObstacleKind.cityPet),
          equals(MoveAndGoObstacleKind.cityAwning),
          equals(MoveAndGoObstacleKind.cityTrafficLight),
        ),
      );

      // Render several frames of City Street and verify zero exceptions / zero Text.
      await _advanceAndPump(tester, clock, const Duration(milliseconds: 1000));
      expect(tester.takeException(), isNull);
      expect(find.byType(Text), findsNothing);
    },
  );

  testWidgets(
    'environment picker opens on City Street, switches to Forest Trail on tap, and never changes on its own through a celebration',
    (tester) async {
      final audio = _FakeAudioPort();
      final clock = _FakeClock(DateTime(2026, 12, 7, 10, 0));
      final game = await _enterMoveAndGo(tester, audio: audio, clock: clock);

      expect(
        game.controller.environment,
        equals(MoveAndGoEnvironment.cityStreet),
      );
      expect(game.backgroundColor(), equals(MoveAndGoGame.citySkyColor));
      expect(find.bySemanticsLabel('City Street'), findsOneWidget);
      expect(find.bySemanticsLabel('Forest Trail'), findsOneWidget);
      expect(find.byType(Text), findsNothing);

      await _tapEnvironment(tester, 'Forest Trail');

      expect(
        game.controller.environment,
        equals(MoveAndGoEnvironment.forestTrail),
      );
      expect(game.backgroundColor(), isNot(equals(MoveAndGoGame.citySkyColor)));
      expect(find.byType(Text), findsNothing);

      await _advanceAndPump(
        tester,
        clock,
        MoveAndGoController.initialPromptDelay,
      );
      for (var step = 1; step <= 5; step++) {
        await _tapArrow(tester, game.controller.currentDirection);
        await _advanceAndPump(
          tester,
          clock,
          MoveAndGoController.reactionDuration,
        );
      }
      await _advanceAndPump(
        tester,
        clock,
        MoveAndGoController.celebrationDuration,
      );

      expect(
        game.controller.environment,
        equals(MoveAndGoEnvironment.forestTrail),
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'the chosen environment survives leaving Move & Go via the two-tap Home button and coming back',
    (tester) async {
      final audio = _FakeAudioPort();
      final clock = _FakeClock(DateTime(2026, 12, 7, 10, 0));
      var game = await _enterMoveAndGo(tester, audio: audio, clock: clock);

      await _tapEnvironment(tester, 'Forest Trail');
      expect(
        game.controller.environment,
        equals(MoveAndGoEnvironment.forestTrail),
      );

      await tapHomeToReturn(tester);
      await pumpStorybookFade(tester);
      expect(find.byType(MoveAndGoStage), findsNothing);

      await tester.tap(find.bySemanticsLabel('Move & Go'));
      await tester.pump();
      await tester.pump();
      await pumpStorybookFade(tester);
      await tester.pump(const Duration(milliseconds: 50));
      game = tester
          .widget<GameWidget<MoveAndGoGame>>(
            find.byType(GameWidget<MoveAndGoGame>),
          )
          .game!;

      expect(
        game.controller.environment,
        equals(MoveAndGoEnvironment.forestTrail),
      );
    },
  );

  testWidgets(
    'a fresh app launch opens Move & Go on City Street again because the choice is session-only',
    (tester) async {
      final audio = _FakeAudioPort();
      final clock = _FakeClock(DateTime(2026, 12, 7, 10, 0));
      final settings = InMemorySettingsStore();
      var game = await _enterMoveAndGo(
        tester,
        audio: audio,
        clock: clock,
        settings: settings,
      );
      await _tapEnvironment(tester, 'Forest Trail');
      expect(
        game.controller.environment,
        equals(MoveAndGoEnvironment.forestTrail),
      );

      await tester.pumpWidget(const SizedBox.shrink());
      game = await _enterMoveAndGo(
        tester,
        audio: audio,
        clock: clock,
        settings: settings,
      );

      expect(
        game.controller.environment,
        equals(MoveAndGoEnvironment.cityStreet),
      );
    },
  );

  testWidgets(
    'scrolls Forest Trail trees and City Street buildings continuously across multiple full scroll cycles without exceptions or Text widgets',
    (tester) async {
      final audio = _FakeAudioPort();
      final clock = _FakeClock(DateTime(2026, 12, 7, 10, 0));
      final game = await _enterMoveAndGo(tester, audio: audio, clock: clock);

      await _advanceAndPump(
        tester,
        clock,
        MoveAndGoController.initialPromptDelay,
      );

      expect(
        game.controller.environment,
        equals(MoveAndGoEnvironment.cityStreet),
      );

      // Scroll through multiple full cycles in City Street (> 3.0 units of scrollDistance).
      final cityStartDistance = game.backdrop.scrollDistance;
      var previousDistance = cityStartDistance;
      for (var frame = 0; frame < 50; frame++) {
        await tester.pump(const Duration(milliseconds: 50));
        final currentDistance = game.backdrop.scrollDistance;
        expect(currentDistance, greaterThan(previousDistance));
        expect(game.backdrop.scrollOffset, inInclusiveRange(0.0, 1.0));
        expect(game.backdrop.scrollOffset, lessThan(1.0));
        previousDistance = currentDistance;
      }
      expect(
        game.backdrop.scrollDistance - cityStartDistance,
        greaterThan(3.0),
      );
      expect(tester.takeException(), isNull);
      expect(find.byType(Text), findsNothing);

      await _tapEnvironment(tester, 'Forest Trail');
      await tester.pump(const Duration(milliseconds: 50));
      expect(
        game.controller.environment,
        equals(MoveAndGoEnvironment.forestTrail),
      );

      // Scroll through multiple full cycles in Forest Trail (> 3.0 units of scrollDistance).
      final forestStartDistance = game.backdrop.scrollDistance;
      previousDistance = forestStartDistance;
      for (var frame = 0; frame < 50; frame++) {
        await tester.pump(const Duration(milliseconds: 50));
        final currentDistance = game.backdrop.scrollDistance;
        expect(currentDistance, greaterThan(previousDistance));
        expect(game.backdrop.scrollOffset, inInclusiveRange(0.0, 1.0));
        expect(game.backdrop.scrollOffset, lessThan(1.0));
        previousDistance = currentDistance;
      }
      expect(
        game.backdrop.scrollDistance - forestStartDistance,
        greaterThan(3.0),
      );
      expect(tester.takeException(), isNull);
      expect(find.byType(Text), findsNothing);
    },
  );

  testWidgets(
    'renders every Forest Trail and City Street obstacle including both down obstacle variants without exceptions or Text widgets',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1366, 1024));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      Future<Set<MoveAndGoObstacleKind>> pumpEnvironmentObstacles({
        required MoveAndGoEnvironment environment,
        required int seed,
      }) async {
        final audio = _FakeAudioPort();
        final clock = _FakeClock(DateTime(2026, 12, 7, 10, 0));
        final parentSettings = ParentSettingsController(
          settings: InMemorySettingsStore(),
          clock: clock,
        );
        addTearDown(parentSettings.dispose);

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: MoveAndGoStage(
                world: WorldRegistry.byId(WorldId.moveAndGo),
                clock: clock,
                parentSettings: parentSettings,
                audio: audio,
                initialEnvironment: environment,
                random: math.Random(seed),
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));

        final game = tester
            .widget<GameWidget<MoveAndGoGame>>(
              find.byType(GameWidget<MoveAndGoGame>),
            )
            .game!;

        await _advanceAndPump(
          tester,
          clock,
          MoveAndGoController.initialPromptDelay,
        );

        final renderedKinds = <MoveAndGoObstacleKind>{};
        for (var i = 0; i < 36; i++) {
          renderedKinds.add(game.controller.currentObstacleKind);
          // Pump midway through approach so the obstacle renders prominently.
          await _advanceAndPump(
            tester,
            clock,
            const Duration(milliseconds: 1200),
          );
          expect(tester.takeException(), isNull);
          expect(find.byType(Text), findsNothing);

          if (game.controller.completedStreak ==
              MoveAndGoController.promptsPerCelebration - 1) {
            await _advanceAndPump(
              tester,
              clock,
              MoveAndGoController.obstacleApproachDuration,
            );
            await _advanceAndPump(
              tester,
              clock,
              MoveAndGoController.stumbleRubDuration,
            );
            await _advanceAndPump(
              tester,
              clock,
              MoveAndGoController.jumpBackUpDuration,
            );
          } else {
            await _tapArrow(tester, game.controller.currentDirection);
            await _advanceAndPump(
              tester,
              clock,
              MoveAndGoController.reactionDuration,
            );
          }
        }
        return renderedKinds;
      }

      final forestRendered = await pumpEnvironmentObstacles(
        environment: MoveAndGoEnvironment.forestTrail,
        seed: 77,
      );
      expect(
        forestRendered,
        containsAll(const [
          MoveAndGoObstacleKind.forestLog,
          MoveAndGoObstacleKind.forestBranch,
          MoveAndGoObstacleKind.forestLogArch,
          MoveAndGoObstacleKind.forestBoulder,
        ]),
      );

      final cityRendered = await pumpEnvironmentObstacles(
        environment: MoveAndGoEnvironment.cityStreet,
        seed: 42,
      );
      expect(
        cityRendered,
        containsAll(const [
          MoveAndGoObstacleKind.cityCar,
          MoveAndGoObstacleKind.cityPerson,
          MoveAndGoObstacleKind.cityPet,
          MoveAndGoObstacleKind.cityAwning,
          MoveAndGoObstacleKind.cityTrafficLight,
        ]),
      );
    },
  );

  testWidgets(
    'Move & Go mounts RiveActorSlot with moveRunner contract and WindDownFade',
    (tester) async {
      expect(
        RiveActorContracts.moveRunner.assetPath,
        equals('assets/rive/move_runner.riv'),
      );
      expect(RiveActorContracts.moveRunner.artboard, equals('MoveRunner'));
      expect(
        RiveActorContracts.moveRunner.artboardSize,
        equals(const Size(220, 260)),
      );
      expect(
        RiveActorContracts.moveRunner.stateMachine,
        equals('MoveRunnerMachine'),
      );
      expect(
        RiveActorContracts.moveRunner.viewModel,
        equals('MoveRunner Data'),
      );
      expect(
        RiveActorContracts.moveRunner.properties.map((p) => (p.name, p.type)),
        containsAll([
          ('isSleeping', RivePropertyType.boolean),
          ('pose', RivePropertyType.string),
          ('reactionProgress', RivePropertyType.number),
          ('bounce', RivePropertyType.trigger),
        ]),
      );

      final clock = _FakeClock(DateTime(2026, 4, 15, 10, 0));
      final audio = _FakeAudioPort();
      final game = await _enterMoveAndGo(tester, audio: audio, clock: clock);

      expect(game.runnerSlot, isA<RiveActorSlot<TrailRunnerComponent>>());
      expect(game.runnerSlot.contract, equals(RiveActorContracts.moveRunner));
      expect(game.fade.nightness, equals(0.0));
      expect(
        game.world.children.whereType<SleepAtmosphereComponent>(),
        hasLength(1),
      );
    },
  );

  testWidgets(
    'Move & Go celebration uses calm FloatingStarParticles and stage layers PaperGrainOverlay',
    (tester) async {
      final clock = _FakeClock(DateTime(2026, 4, 15, 10, 0));
      final audio = _FakeAudioPort();
      final game = await _enterMoveAndGo(tester, audio: audio, clock: clock);

      expect(find.byType(PaperGrainOverlay), findsOneWidget);

      await _advanceAndPump(
        tester,
        clock,
        MoveAndGoController.initialPromptDelay,
      );

      for (var i = 0; i < MoveAndGoController.promptsPerCelebration; i++) {
        await _tapArrow(tester, game.controller.currentDirection);
        await _advanceAndPump(
          tester,
          clock,
          MoveAndGoController.reactionDuration,
        );
      }

      expect(game.controller.phase, equals(MoveAndGoPhase.celebrating));
      expect(
        game.world.children.whereType<FloatingStarParticles>(),
        isNotEmpty,
      );
    },
  );
}
