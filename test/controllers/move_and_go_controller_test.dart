import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:playbox/controllers/move_and_go_controller.dart';
import 'package:playbox/controllers/parent_settings_controller.dart';
import 'package:playbox/ports/audio_port.dart';
import 'package:playbox/ports/clock.dart';
import 'package:playbox/ports/routed_audio_port.dart';
import 'package:playbox/ports/settings_store.dart';

class _FakeClock implements Clock {
  _FakeClock(this._now);

  DateTime _now;

  void advance(Duration delta) {
    _now = _now.add(delta);
  }

  @override
  DateTime now() => _now;
}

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

({
  MoveAndGoController controller,
  _RecordingAudioPort rawAudio,
  _FakeClock clock,
  ParentSettingsController parentSettings,
}) _createHarness({
  DateTime? now,
  int seed = 7,
  bool useRoutedAudio = true,
  bool startQuietMode = false,
  double masterVolume = 1.0,
  bool startWindDown = false,
}) {
  final clock = _FakeClock(now ?? DateTime(2026, 12, 7, 10, 0));
  final rawAudio = _RecordingAudioPort();
  final parentSettings = ParentSettingsController(
    settings: InMemorySettingsStore(),
    clock: clock,
  );
  if (startQuietMode) {
    parentSettings.setQuietMode(true);
  }
  if (masterVolume != 1.0) {
    parentSettings.setMasterVolume(masterVolume);
  }
  if (startWindDown) {
    parentSettings.triggerWindDownNow();
  }
  final AudioPort audio = useRoutedAudio
      ? RoutedAudioPort(delegate: rawAudio, settings: parentSettings)
      : rawAudio;
  final controller = MoveAndGoController(
    audio: audio,
    clock: clock,
    parentSettings: parentSettings,
    random: math.Random(seed),
  );
  addTearDown(() {
    controller.dispose();
    parentSettings.dispose();
  });
  return (
    controller: controller,
    rawAudio: rawAudio,
    clock: clock,
    parentSettings: parentSettings,
  );
}

void main() {
  test(
    'starts awake with an active Prompt and speaks the synchronized voice cue after the brief intro beat',
    () {
      final harness = _createHarness(seed: 1);
      final controller = harness.controller;
      final events = <MoveAndGoEffectEvent>[];
      final sub = controller.effects.listen(events.add);
      addTearDown(sub.cancel);

      expect(controller.viewportSize, equals(const Size(1366, 1024)));
      expect(controller.isSleeping, isFalse);
      expect(controller.isPrompting, isTrue);
      expect(controller.runnerPose, equals(RunnerPose.jogging));
      expect(controller.completedStreak, equals(0));
      expect(harness.rawAudio.played, isEmpty);

      harness.clock.advance(MoveAndGoController.initialPromptDelay);
      controller.tick();

      expect(harness.rawAudio.played, hasLength(1));
      expect(
        harness.rawAudio.played.single.cue,
        equals(MoveAndGoController.spokenCueFor(controller.currentDirection)),
      );
      expect(
        harness.rawAudio.played.single.intensity,
        equals(SoundIntensity.spokenPrompt),
      );
      expect(events.single.type, equals(MoveAndGoEffectType.promptCue));
      expect(events.single.direction, equals(controller.currentDirection));
    },
  );

  test(
    'matching directional press triggers exaggerated runner action, reward cue, sparkles, and advances to a non-repeating Prompt',
    () {
      final harness = _createHarness(seed: 3);
      final controller = harness.controller;
      final events = <MoveAndGoEffectEvent>[];
      final sub = controller.effects.listen(events.add);
      addTearDown(sub.cancel);

      harness.clock.advance(MoveAndGoController.initialPromptDelay);
      controller.tick();
      harness.rawAudio.played.clear();
      events.clear();

      MoveDirection? previous;
      for (var step = 1; step <= 4; step++) {
        final target = controller.currentDirection;
        if (previous != null) {
          expect(target, isNot(equals(previous)));
        }

        controller.pressDirection(target);

        expect(controller.isReacting, isTrue);
        expect(controller.completedStreak, equals(step));
        expect(
          controller.runnerPose,
          equals(switch (target) {
            MoveDirection.left => RunnerPose.dodgeLeft,
            MoveDirection.right => RunnerPose.dodgeRight,
            MoveDirection.up => RunnerPose.jumpUp,
            MoveDirection.down => RunnerPose.duckDown,
          }),
        );
        expect(harness.rawAudio.played.last.cue, equals(SoundCue.moveStepReward));
        expect(events.last.type, equals(MoveAndGoEffectType.stepReward));
        expect(events.last.direction, equals(target));

        previous = target;
        harness.clock.advance(MoveAndGoController.reactionDuration);
        controller.tick();

        expect(controller.isPrompting, isTrue);
        expect(controller.runnerPose, equals(RunnerPose.jogging));
        expect(controller.currentDirection, isNot(equals(previous)));
        expect(
          harness.rawAudio.played.last.cue,
          equals(MoveAndGoController.spokenCueFor(controller.currentDirection)),
        );
        expect(
          harness.rawAudio.played.last.intensity,
          equals(SoundIntensity.spokenPrompt),
        );
      }
    },
  );

  test(
    'non-prompted arrow press plays gentle wiggle in tapped direction and re-pulses target without buzzers or streak loss',
    () {
      final harness = _createHarness(seed: 2);
      final controller = harness.controller;
      final events = <MoveAndGoEffectEvent>[];
      final sub = controller.effects.listen(events.add);
      addTearDown(sub.cancel);

      harness.clock.advance(MoveAndGoController.initialPromptDelay);
      controller.tick();
      harness.rawAudio.played.clear();
      events.clear();

      final target = controller.currentDirection;
      final wrongDirection = MoveDirection.values.firstWhere(
        (d) => d != target,
      );
      final pulseBefore = controller.promptPulseVersion;

      controller.pressDirection(wrongDirection);

      expect(controller.isPrompting, isTrue);
      expect(controller.currentDirection, equals(target));
      expect(controller.completedStreak, equals(0));
      expect(controller.promptPulseVersion, greaterThan(pulseBefore));
      expect(
        controller.runnerPose,
        equals(switch (wrongDirection) {
          MoveDirection.left => RunnerPose.wiggleLeft,
          MoveDirection.right => RunnerPose.wiggleRight,
          MoveDirection.up => RunnerPose.wiggleUp,
          MoveDirection.down => RunnerPose.wiggleDown,
        }),
      );
      expect(harness.rawAudio.played, hasLength(1));
      expect(
        harness.rawAudio.played.single.cue,
        equals(SoundCue.moveGentleWiggle),
      );
      expect(events.single.type, equals(MoveAndGoEffectType.gentleWiggle));
      expect(events.single.direction, equals(wrongDirection));

      harness.clock.advance(MoveAndGoController.wiggleDuration);
      controller.tick();
      expect(controller.runnerPose, equals(RunnerPose.jogging));
    },
  );

  test(
    'completing 5th directional Prompt performs its directional reaction first, then enters rainbow dance celebration cleanly without overlapping audio',
    () {
      final harness = _createHarness(seed: 11);
      final controller = harness.controller;
      final events = <MoveAndGoEffectEvent>[];
      final sub = controller.effects.listen(events.add);
      addTearDown(sub.cancel);

      harness.clock.advance(MoveAndGoController.initialPromptDelay);
      controller.tick();

      for (var step = 1; step <= 4; step++) {
        controller.pressDirection(controller.currentDirection);
        harness.clock.advance(MoveAndGoController.reactionDuration);
        controller.tick();
      }
      expect(controller.completedStreak, equals(4));

      harness.rawAudio.played.clear();
      events.clear();

      final fifthDirection = controller.currentDirection;
      controller.pressDirection(fifthDirection);

      // 5th prompt performs its exaggerated directional action first with step reward only.
      expect(controller.isReacting, isTrue);
      expect(controller.isCelebrating, isFalse);
      expect(controller.completedStreak, equals(5));
      expect(
        controller.runnerPose,
        equals(switch (fifthDirection) {
          MoveDirection.left => RunnerPose.dodgeLeft,
          MoveDirection.right => RunnerPose.dodgeRight,
          MoveDirection.up => RunnerPose.jumpUp,
          MoveDirection.down => RunnerPose.duckDown,
        }),
      );
      expect(
        harness.rawAudio.played.map((e) => e.cue),
        equals([SoundCue.moveStepReward]),
      );
      expect(
        events.map((e) => e.type),
        equals([MoveAndGoEffectType.stepReward]),
      );

      // Once reaction finishes, transition cleanly into rainbow celebration + fanfare.
      harness.rawAudio.played.clear();
      events.clear();
      harness.clock.advance(MoveAndGoController.reactionDuration);
      controller.tick();

      expect(controller.isCelebrating, isTrue);
      expect(controller.runnerPose, equals(RunnerPose.celebrateDance));
      expect(controller.completedStreak, equals(5));
      expect(
        harness.rawAudio.played.map((e) => e.cue),
        equals([SoundCue.celebrationFanfare]),
      );
      expect(
        harness.rawAudio.played.single.intensity,
        equals(SoundIntensity.loudAlert),
      );
      expect(
        events.map((e) => e.type),
        equals([MoveAndGoEffectType.rainbowCelebration]),
      );
      expect(events.single.subdued, isFalse);

      harness.clock.advance(MoveAndGoController.celebrationDuration);
      controller.tick();

      expect(controller.isPrompting, isTrue);
      expect(controller.runnerPose, equals(RunnerPose.jogging));
      expect(controller.completedStreak, equals(0));
      expect(
        harness.rawAudio.played.last.cue,
        equals(MoveAndGoController.spokenCueFor(controller.currentDirection)),
      );
    },
  );

  test(
    'idle Prompt gently repeats spoken voice nudge and arrow pulse every ~4.5s without timing out',
    () {
      final harness = _createHarness(seed: 5);
      final controller = harness.controller;
      final events = <MoveAndGoEffectEvent>[];
      final sub = controller.effects.listen(events.add);
      addTearDown(sub.cancel);

      harness.clock.advance(MoveAndGoController.initialPromptDelay);
      controller.tick();
      harness.rawAudio.played.clear();
      events.clear();

      final target = controller.currentDirection;
      final pulseBefore = controller.promptPulseVersion;

      harness.clock.advance(const Duration(milliseconds: 4400));
      controller.tick();
      expect(harness.rawAudio.played, isEmpty);

      harness.clock.advance(const Duration(milliseconds: 100));
      controller.tick();
      expect(controller.currentDirection, equals(target));
      expect(controller.isPrompting, isTrue);
      expect(controller.promptPulseVersion, greaterThan(pulseBefore));
      expect(harness.rawAudio.played, hasLength(1));
      expect(
        harness.rawAudio.played.single.cue,
        equals(MoveAndGoController.spokenCueFor(target)),
      );
      expect(
        harness.rawAudio.played.single.intensity,
        equals(SoundIntensity.spokenPrompt),
      );
      expect(events.single.type, equals(MoveAndGoEffectType.promptNudge));

      harness.clock.advance(MoveAndGoController.idleRepeatInterval);
      controller.tick();
      expect(harness.rawAudio.played, hasLength(2));
      expect(controller.currentDirection, equals(target));
    },
  );

  test(
    'tapping the animated runner directly bounces it and replays the current spoken Prompt',
    () {
      final harness = _createHarness(seed: 9);
      final controller = harness.controller;
      final events = <MoveAndGoEffectEvent>[];
      final sub = controller.effects.listen(events.add);
      addTearDown(sub.cancel);

      expect(controller.isRunnerHit(controller.runnerPosition), isTrue);
      expect(
        controller.isRunnerHit(controller.runnerPosition.translate(80, 40)),
        isTrue,
      );
      expect(controller.isRunnerHit(const Offset(100, 100)), isFalse);

      harness.clock.advance(MoveAndGoController.initialPromptDelay);
      controller.tick();
      harness.rawAudio.played.clear();
      events.clear();

      final target = controller.currentDirection;
      final pulseBefore = controller.promptPulseVersion;

      controller.tapRunner();

      expect(controller.currentDirection, equals(target));
      expect(controller.promptPulseVersion, greaterThan(pulseBefore));
      expect(harness.rawAudio.played, hasLength(1));
      expect(
        harness.rawAudio.played.single.cue,
        equals(MoveAndGoController.spokenCueFor(target)),
      );
      expect(
        harness.rawAudio.played.single.intensity,
        equals(SoundIntensity.spokenPrompt),
      );
      expect(events.single.type, equals(MoveAndGoEffectType.runnerBounce));
    },
  );

  test(
    'tapping runner during reacting or celebrating emits a silent runnerBounce without replaying the completed spoken Prompt',
    () {
      final harness = _createHarness(seed: 10);
      final controller = harness.controller;
      final events = <MoveAndGoEffectEvent>[];
      final sub = controller.effects.listen(events.add);
      addTearDown(sub.cancel);

      harness.clock.advance(MoveAndGoController.initialPromptDelay);
      controller.tick();

      // Advance through 4 prompts, testing a runner tap during reacting on step 1.
      for (var step = 1; step <= 4; step++) {
        controller.pressDirection(controller.currentDirection);
        if (step == 1) {
          expect(controller.isReacting, isTrue);
          harness.rawAudio.played.clear();
          events.clear();
          final pulseBefore = controller.promptPulseVersion;

          controller.tapRunner();

          expect(harness.rawAudio.played, isEmpty);
          expect(controller.promptPulseVersion, equals(pulseBefore));
          expect(events.single.type, equals(MoveAndGoEffectType.runnerBounce));
        }
        harness.clock.advance(MoveAndGoController.reactionDuration);
        controller.tick();
      }

      // Complete 5th prompt -> reaction -> celebration, then tap runner during celebration.
      controller.pressDirection(controller.currentDirection);
      harness.clock.advance(MoveAndGoController.reactionDuration);
      controller.tick();
      expect(controller.isCelebrating, isTrue);

      harness.rawAudio.played.clear();
      events.clear();
      final pulseBefore = controller.promptPulseVersion;

      controller.tapRunner();

      expect(harness.rawAudio.played, isEmpty);
      expect(controller.promptPulseVersion, equals(pulseBefore));
      expect(events.single.type, equals(MoveAndGoEffectType.runnerBounce));
    },
  );

  test(
    'Quiet Mode softens spoken Prompts, silences celebration fanfare, subdues sparkles, and disables idle voice nudges while keeping runner tap replay',
    () {
      final harness = _createHarness(
        seed: 13,
        startQuietMode: true,
        masterVolume: 0.8,
      );
      final controller = harness.controller;
      final events = <MoveAndGoEffectEvent>[];
      final sub = controller.effects.listen(events.add);
      addTearDown(sub.cancel);

      harness.clock.advance(MoveAndGoController.initialPromptDelay);
      controller.tick();

      expect(harness.rawAudio.played, hasLength(1));
      expect(
        harness.rawAudio.played.single.cue,
        equals(MoveAndGoController.spokenCueFor(controller.currentDirection)),
      );
      expect(harness.rawAudio.played.single.volume, closeTo(0.4, 0.001));

      harness.rawAudio.played.clear();
      harness.clock.advance(const Duration(seconds: 10));
      controller.tick();
      expect(harness.rawAudio.played, isEmpty);

      controller.tapRunner();
      expect(harness.rawAudio.played, hasLength(1));
      expect(
        harness.rawAudio.played.single.cue,
        equals(MoveAndGoController.spokenCueFor(controller.currentDirection)),
      );
      expect(harness.rawAudio.played.single.volume, closeTo(0.4, 0.001));

      for (var step = 1; step <= 4; step++) {
        controller.pressDirection(controller.currentDirection);
        harness.clock.advance(MoveAndGoController.reactionDuration);
        controller.tick();
      }
      harness.rawAudio.played.clear();
      events.clear();

      controller.pressDirection(controller.currentDirection);
      expect(controller.isReacting, isTrue);
      expect(
        harness.rawAudio.played.map((e) => e.cue),
        equals([SoundCue.moveStepReward]),
      );

      harness.clock.advance(MoveAndGoController.reactionDuration);
      controller.tick();
      expect(controller.isCelebrating, isTrue);
      expect(
        harness.rawAudio.played.any((e) => e.cue == SoundCue.celebrationFanfare),
        isFalse,
      );
      expect(events.every((e) => e.subdued), isTrue);
    },
  );

  test(
    'scheduled Wind-Down lets child finish the active Prompt, then sleeps with yawn/chime taps and wakes to a fresh Prompt',
    () {
      final harness = _createHarness(seed: 17);
      final controller = harness.controller;
      final events = <MoveAndGoEffectEvent>[];
      final sub = controller.effects.listen(events.add);
      addTearDown(sub.cancel);

      harness.clock.advance(MoveAndGoController.initialPromptDelay);
      controller.tick();
      harness.rawAudio.played.clear();
      events.clear();

      harness.parentSettings.startWindDown(const Duration(minutes: 10));
      harness.clock.advance(const Duration(minutes: 10));
      harness.parentSettings.tick();

      expect(harness.parentSettings.windDownActive, isTrue);
      expect(controller.isWindDownPending, isTrue);
      expect(controller.isSleeping, isFalse);

      harness.clock.advance(const Duration(seconds: 10));
      controller.tick();
      expect(harness.rawAudio.played, isEmpty);

      controller.pressDirection(controller.currentDirection);
      expect(controller.isReacting, isTrue);
      expect(harness.rawAudio.played.single.cue, equals(SoundCue.moveStepReward));

      harness.clock.advance(MoveAndGoController.reactionDuration);
      controller.tick();

      expect(controller.isSleeping, isTrue);
      expect(controller.isWindDownPending, isFalse);
      expect(controller.runnerPose, equals(RunnerPose.sleeping));

      harness.rawAudio.played.clear();
      events.clear();

      controller.interactDuringSleep(position: const Offset(500, 400));
      controller.tapRunner(position: const Offset(683, 640));
      controller.pressDirection(MoveDirection.left);
      expect(
        harness.rawAudio.played.map((e) => e.cue),
        equals([
          SoundCue.windDownYawn,
          SoundCue.windDownChime,
          SoundCue.windDownYawn,
        ]),
      );
      expect(events.every((e) => e.type == MoveAndGoEffectType.sleepyZzz), isTrue);
      expect(events.first.position, equals(const Offset(500, 400)));

      harness.rawAudio.played.clear();
      harness.parentSettings.wakeUp();
      expect(controller.isSleeping, isFalse);
      expect(controller.isPrompting, isTrue);
      expect(controller.runnerPose, equals(RunnerPose.jogging));

      harness.clock.advance(MoveAndGoController.initialPromptDelay);
      controller.tick();
      expect(harness.rawAudio.played, hasLength(1));
      expect(
        harness.rawAudio.played.single.cue,
        equals(MoveAndGoController.spokenCueFor(controller.currentDirection)),
      );
    },
  );

  test(
    'immediate Sleep Now from Parent Corner sleeps right away and new calendar day wakes cleanly',
    () {
      final harness = _createHarness(
        now: DateTime(2026, 12, 7, 20, 0),
        seed: 21,
      );
      final controller = harness.controller;

      harness.clock.advance(MoveAndGoController.initialPromptDelay);
      controller.tick();
      harness.rawAudio.played.clear();

      harness.parentSettings.triggerWindDownNow();
      expect(controller.isSleeping, isTrue);
      expect(controller.isWindDownPending, isFalse);
      expect(controller.runnerPose, equals(RunnerPose.sleeping));

      harness.clock.advance(const Duration(hours: 12));
      harness.parentSettings.tick();

      expect(harness.parentSettings.windDownActive, isFalse);
      expect(controller.isSleeping, isFalse);
      expect(controller.isPrompting, isTrue);
      expect(controller.runnerPose, equals(RunnerPose.jogging));
    },
  );
}
