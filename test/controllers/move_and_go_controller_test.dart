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
  MoveAndGoEnvironment initialEnvironment = MoveAndGoEnvironment.forestTrail,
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
    initialEnvironment: initialEnvironment,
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
    'starts awake with an active Prompt, moving path, and obstacle at horizon that approaches smoothly until matched in time',
    () {
      final harness = _createHarness(seed: 1);
      final controller = harness.controller;
      final events = <MoveAndGoEffectEvent>[];
      final sub = controller.effects.listen(events.add);
      addTearDown(sub.cancel);

      expect(controller.viewportSize, equals(const Size(1366, 1024)));
      expect(controller.isSleeping, isFalse);
      expect(controller.isPrompting, isTrue);
      expect(controller.isPathMoving, isTrue);
      expect(controller.obstacleProgress, equals(0.0));
      expect(controller.runnerPose, equals(RunnerPose.jogging));
      expect(controller.completedStreak, equals(0));
      expect(harness.rawAudio.played, isEmpty);

      harness.clock.advance(MoveAndGoController.initialPromptDelay);
      controller.tick();

      expect(controller.obstacleProgress, equals(0.0));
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

      // Halfway through approach: obstacle smoothly advances toward the runner.
      final halfApproach = Duration(
        milliseconds:
            MoveAndGoController.obstacleApproachDuration.inMilliseconds ~/ 2,
      );
      harness.clock.advance(halfApproach);
      controller.tick();
      expect(controller.isPrompting, isTrue);
      expect(controller.isPathMoving, isTrue);
      expect(controller.obstacleProgress, closeTo(0.5, 0.02));

      // Pressing matching arrow before collision reacts and zips obstacle past runner.
      final progressAtPress = controller.obstacleProgress;
      controller.pressDirection(controller.currentDirection);
      expect(controller.isReacting, isTrue);
      expect(controller.isPathMoving, isTrue);

      harness.clock.advance(
        Duration(
          milliseconds:
              MoveAndGoController.reactionDuration.inMilliseconds ~/ 2,
        ),
      );
      controller.tick();
      expect(controller.isReacting, isTrue);
      expect(controller.obstacleProgress, greaterThan(progressAtPress));

      harness.clock.advance(
        Duration(
          milliseconds:
              MoveAndGoController.reactionDuration.inMilliseconds -
                  MoveAndGoController.reactionDuration.inMilliseconds ~/ 2,
        ),
      );
      controller.tick();
      expect(controller.isPrompting, isTrue);
      expect(controller.obstacleProgress, equals(0.0));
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
      expect(controller.obstacleProgress, greaterThan(0.0));

      // Non-prompted wiggle must never stall obstacle collision unfairly.
      harness.clock.advance(
        MoveAndGoController.obstacleApproachDuration -
            MoveAndGoController.wiggleDuration,
      );
      controller.tick();
      expect(controller.phase, equals(MoveAndGoPhase.stumbled));
      expect(controller.isStumbled, isTrue);
      expect(controller.isPathMoving, isFalse);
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
        equals([SoundCue.celebrationFanfare, praiseCues.first]),
      );
      expect(
        harness.rawAudio.played.map((e) => e.intensity),
        equals([SoundIntensity.loudAlert, SoundIntensity.spokenPrompt]),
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
    'mid-approach encouragement gently repeats spoken voice nudge and arrow pulse at idleRepeatInterval before collision',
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

      harness.clock.advance(
        MoveAndGoController.idleRepeatInterval -
            const Duration(milliseconds: 100),
      );
      controller.tick();
      expect(harness.rawAudio.played, isEmpty);

      harness.clock.advance(const Duration(milliseconds: 100));
      controller.tick();
      expect(controller.currentDirection, equals(target));
      expect(controller.isPrompting, isTrue);
      expect(controller.obstacleProgress, greaterThan(0.4));
      expect(controller.obstacleProgress, lessThan(1.0));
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
      harness.clock.advance(MoveAndGoController.idleRepeatInterval);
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
      final praise = harness.rawAudio.played.last;
      expect(praise.cue, equals(praiseCues.first));
      expect(praise.intensity, equals(SoundIntensity.spokenPrompt));
      expect(
        praise.volume,
        closeTo(0.8 * RoutedAudioPort.quietModeSpokenScale, 0.001),
      );
      expect(events.every((e) => e.subdued), isTrue);
    },
  );

  test('each 5-Prompt celebration speaks the next praise phrase in rotation, wrapping after the last', () {
    final harness = _createHarness(seed: 21);
    final controller = harness.controller;

    harness.clock.advance(MoveAndGoController.initialPromptDelay);
    controller.tick();

    final spoken = <SoundCue>[];
    for (
      var celebration = 0;
      celebration < praiseCues.length + 1;
      celebration++
    ) {
      for (
        var step = 1;
        step <= MoveAndGoController.promptsPerCelebration;
        step++
      ) {
        controller.pressDirection(controller.currentDirection);
        harness.clock.advance(MoveAndGoController.reactionDuration);
        controller.tick();
      }
      expect(controller.isCelebrating, isTrue);
      spoken.add(
        harness.rawAudio.played
            .lastWhere((e) => praiseCues.contains(e.cue))
            .cue,
      );
      harness.clock.advance(MoveAndGoController.celebrationDuration);
      controller.tick();
    }

    expect(spoken, equals([...praiseCues, praiseCues.first]));
  });

  test('a 5-Prompt celebration that begins while Wind-Down is pending still praises, then sleeps', () {
    final harness = _createHarness(seed: 23);
    final controller = harness.controller;

    harness.clock.advance(MoveAndGoController.initialPromptDelay);
    controller.tick();
    for (var step = 1; step <= 4; step++) {
      controller.pressDirection(controller.currentDirection);
      harness.clock.advance(MoveAndGoController.reactionDuration);
      controller.tick();
    }
    controller.pressDirection(controller.currentDirection);
    harness.parentSettings.startWindDown(MoveAndGoController.reactionDuration);
    harness.rawAudio.played.clear();

    harness.clock.advance(MoveAndGoController.reactionDuration);
    harness.parentSettings.tick();
    expect(controller.isWindDownPending, isTrue);
    controller.tick();

    expect(controller.isCelebrating, isTrue);
    expect(
      harness.rawAudio.played.map((e) => e.cue),
      contains(praiseCues.first),
    );

    harness.clock.advance(MoveAndGoController.celebrationDuration);
    controller.tick();
    expect(controller.isSleeping, isTrue);
  });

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

      harness.parentSettings.startWindDown(const Duration(seconds: 2));
      harness.clock.advance(const Duration(seconds: 2));
      harness.parentSettings.tick();

      expect(harness.parentSettings.windDownActive, isTrue);
      expect(controller.isWindDownPending, isTrue);
      expect(controller.isSleeping, isFalse);

      harness.clock.advance(const Duration(seconds: 1));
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
      expect(controller.isPathMoving, isTrue);
      expect(controller.runnerPose, equals(RunnerPose.jogging));
    },
  );

  test(
    'letting obstacle reach runner triggers comical stumble, stops path, rubs head, jumps back up, and resumes running without error buzzers',
    () {
      final harness = _createHarness(seed: 19);
      final controller = harness.controller;
      final events = <MoveAndGoEffectEvent>[];
      final sub = controller.effects.listen(events.add);
      addTearDown(sub.cancel);

      harness.clock.advance(MoveAndGoController.initialPromptDelay);
      controller.tick();

      // Complete 2 Prompts first so we verify streak is preserved gently.
      for (var step = 1; step <= 2; step++) {
        controller.pressDirection(controller.currentDirection);
        harness.clock.advance(MoveAndGoController.reactionDuration);
        controller.tick();
      }
      expect(controller.completedStreak, equals(2));

      harness.rawAudio.played.clear();
      events.clear();
      final missedDirection = controller.currentDirection;

      // Advance full approach duration -> obstacle reaches 1.0 and collides.
      harness.clock.advance(MoveAndGoController.obstacleApproachDuration);
      controller.tick();

      expect(controller.phase, equals(MoveAndGoPhase.stumbled));
      expect(controller.isStumbled, isTrue);
      expect(controller.isPathMoving, isFalse);
      expect(controller.obstacleProgress, equals(1.0));
      expect(controller.runnerPose, equals(RunnerPose.fallenRubbingHead));
      expect(controller.completedStreak, equals(2));
      expect(
        harness.rawAudio.played.any(
          (e) => e.intensity == SoundIntensity.loudAlert,
        ),
        isFalse,
      );
      expect(harness.rawAudio.played.last.cue, equals(SoundCue.shapeBounceBack));
      expect(
        harness.rawAudio.played.last.intensity,
        equals(SoundIntensity.standard),
      );
      expect(events.last.type, equals(MoveAndGoEffectType.stumbleBonk));

      // Arrow taps during stumble are ignored; tapping runner gives a silent bounce.
      harness.rawAudio.played.clear();
      events.clear();
      controller.pressDirection(missedDirection);
      expect(harness.rawAudio.played, isEmpty);
      controller.tapRunner();
      expect(harness.rawAudio.played, isEmpty);
      expect(events.single.type, equals(MoveAndGoEffectType.runnerBounce));

      // Beat 2: after stumbleRubDuration, runner springs cheerfully back up.
      harness.rawAudio.played.clear();
      events.clear();
      harness.clock.advance(MoveAndGoController.stumbleRubDuration);
      controller.tick();

      expect(controller.isStumbled, isTrue);
      expect(controller.isPathMoving, isFalse);
      expect(controller.runnerPose, equals(RunnerPose.jumpingBackUp));
      expect(harness.rawAudio.played.single.cue, equals(SoundCue.shapeHintPop));
      expect(
        harness.rawAudio.played.single.intensity,
        equals(SoundIntensity.standard),
      );
      expect(events.single.type, equals(MoveAndGoEffectType.jumpBackUp));

      // After jumpBackUpDuration, path resumes moving with a fresh Prompt at horizon.
      harness.rawAudio.played.clear();
      events.clear();
      harness.clock.advance(MoveAndGoController.jumpBackUpDuration);
      controller.tick();

      expect(controller.isPrompting, isTrue);
      expect(controller.isPathMoving, isTrue);
      expect(controller.runnerPose, equals(RunnerPose.jogging));
      expect(controller.obstacleProgress, equals(0.0));
      expect(controller.currentDirection, isNot(equals(missedDirection)));
      expect(
        harness.rawAudio.played.single.cue,
        equals(MoveAndGoController.spokenCueFor(controller.currentDirection)),
      );
      expect(events.single.type, equals(MoveAndGoEffectType.promptCue));
    },
  );

  test(
    'scheduled Wind-Down pending during collision transitions to sleep cleanly once stumble recovery finishes',
    () {
      final harness = _createHarness(seed: 23);
      final controller = harness.controller;

      harness.clock.advance(MoveAndGoController.initialPromptDelay);
      controller.tick();

      harness.parentSettings.startWindDown(const Duration(seconds: 2));
      harness.clock.advance(const Duration(seconds: 2));
      harness.parentSettings.tick();
      expect(controller.isWindDownPending, isTrue);

      // Let obstacle collide rather than pressing arrow.
      harness.clock.advance(
        MoveAndGoController.obstacleApproachDuration -
            const Duration(seconds: 2),
      );
      controller.tick();
      expect(controller.isStumbled, isTrue);
      expect(controller.isSleeping, isFalse);

      harness.clock.advance(MoveAndGoController.stumbleRubDuration);
      controller.tick();
      expect(controller.runnerPose, equals(RunnerPose.jumpingBackUp));
      expect(controller.isSleeping, isFalse);

      harness.clock.advance(MoveAndGoController.jumpBackUpDuration);
      controller.tick();
      expect(controller.isSleeping, isTrue);
      expect(controller.isPathMoving, isFalse);
      expect(controller.runnerPose, equals(RunnerPose.sleeping));
    },
  );

  test('opens in cityStreet when no initial environment is given', () {
    final clock = _FakeClock(DateTime(2026, 12, 7, 10, 0));
    final parentSettings = ParentSettingsController(
      settings: InMemorySettingsStore(),
      clock: clock,
    );
    final controller = MoveAndGoController(
      audio: _RecordingAudioPort(),
      clock: clock,
      parentSettings: parentSettings,
    );
    addTearDown(() {
      controller.dispose();
      parentSettings.dispose();
    });

    expect(controller.environment, equals(MoveAndGoEnvironment.cityStreet));
  });

  test(
    'never switches environment on its own after 5-Prompt celebrations and keeps spawning environment-matched obstacles',
    () {
      final harness = _createHarness(seed: 31);
      final controller = harness.controller;

      expect(controller.environment, equals(MoveAndGoEnvironment.forestTrail));

      harness.clock.advance(MoveAndGoController.initialPromptDelay);
      controller.tick();

      final forestObstacles = <MoveAndGoObstacleKind>{};
      for (var round = 1; round <= 2; round++) {
        for (var step = 1; step <= 5; step++) {
          forestObstacles.add(controller.currentObstacleKind);
          expect(
            controller.currentObstacleKind,
            switch (controller.currentDirection) {
              MoveDirection.up => equals(MoveAndGoObstacleKind.forestLog),
              MoveDirection.down => anyOf(
                  equals(MoveAndGoObstacleKind.forestBranch),
                  equals(MoveAndGoObstacleKind.forestLogArch),
                ),
              MoveDirection.left ||
              MoveDirection.right =>
                equals(MoveAndGoObstacleKind.forestBoulder),
            },
          );
          controller.pressDirection(controller.currentDirection);
          harness.clock.advance(MoveAndGoController.reactionDuration);
          controller.tick();
        }
        expect(controller.isCelebrating, isTrue);
        harness.clock.advance(MoveAndGoController.celebrationDuration);
        controller.tick();

        expect(controller.isPrompting, isTrue);
        expect(
          controller.environment,
          equals(MoveAndGoEnvironment.forestTrail),
        );
      }
      expect(forestObstacles.length, greaterThanOrEqualTo(2));
    },
  );

  test(
    'selectEnvironment switches the environment, swaps the live obstacle to a matching kind, and notifies once',
    () {
      final harness = _createHarness(seed: 5);
      final controller = harness.controller;
      var notifications = 0;
      controller.addListener(() => notifications++);

      expect(controller.environment, equals(MoveAndGoEnvironment.forestTrail));

      controller.selectEnvironment(MoveAndGoEnvironment.cityStreet);

      expect(controller.environment, equals(MoveAndGoEnvironment.cityStreet));
      expect(notifications, equals(1));
      expect(
        controller.currentObstacleKind,
        anyOf(
          equals(MoveAndGoObstacleKind.cityCar),
          equals(MoveAndGoObstacleKind.cityPerson),
          equals(MoveAndGoObstacleKind.cityPet),
          equals(MoveAndGoObstacleKind.cityAwning),
          equals(MoveAndGoObstacleKind.cityTrafficLight),
        ),
      );

      controller.selectEnvironment(MoveAndGoEnvironment.forestTrail);

      expect(controller.environment, equals(MoveAndGoEnvironment.forestTrail));
      expect(notifications, equals(2));
      expect(
        controller.currentObstacleKind,
        anyOf(
          equals(MoveAndGoObstacleKind.forestBoulder),
          equals(MoveAndGoObstacleKind.forestLog),
          equals(MoveAndGoObstacleKind.forestBranch),
          equals(MoveAndGoObstacleKind.forestLogArch),
        ),
      );
    },
  );

  test('selecting the active environment is a silent no-op', () {
    final harness = _createHarness(seed: 5);
    final controller = harness.controller;
    final obstacleBefore = controller.currentObstacleKind;
    var notifications = 0;
    controller.addListener(() => notifications++);

    controller.selectEnvironment(MoveAndGoEnvironment.forestTrail);

    expect(notifications, equals(0));
    expect(controller.currentObstacleKind, equals(obstacleBefore));
  });

  test(
    'a chosen environment survives the Prompt cycle, celebration, and Wind-Down sleep and wake',
    () {
      final harness = _createHarness(seed: 9);
      final controller = harness.controller;
      controller.selectEnvironment(MoveAndGoEnvironment.cityStreet);

      harness.clock.advance(MoveAndGoController.initialPromptDelay);
      controller.tick();
      for (var step = 1; step <= 5; step++) {
        controller.pressDirection(controller.currentDirection);
        harness.clock.advance(MoveAndGoController.reactionDuration);
        controller.tick();
      }
      harness.clock.advance(MoveAndGoController.celebrationDuration);
      controller.tick();
      expect(controller.environment, equals(MoveAndGoEnvironment.cityStreet));

      harness.parentSettings.startWindDown(const Duration(seconds: 2));
      harness.clock.advance(const Duration(seconds: 2));
      harness.parentSettings.tick();
      controller.pressDirection(controller.currentDirection);
      harness.clock.advance(MoveAndGoController.reactionDuration);
      controller.tick();
      expect(controller.isSleeping, isTrue);
      expect(controller.environment, equals(MoveAndGoEnvironment.cityStreet));

      harness.parentSettings.wakeUp();
      expect(controller.isSleeping, isFalse);
      expect(controller.environment, equals(MoveAndGoEnvironment.cityStreet));
      expect(
        controller.currentObstacleKind,
        anyOf(
          equals(MoveAndGoObstacleKind.cityCar),
          equals(MoveAndGoObstacleKind.cityPerson),
          equals(MoveAndGoObstacleKind.cityPet),
          equals(MoveAndGoObstacleKind.cityAwning),
          equals(MoveAndGoObstacleKind.cityTrafficLight),
        ),
      );
    },
  );

  test(
    'forestTrail environment spawns both forestBranch and forestLogArch for Duck Down prompts alongside logs and boulders',
    () {
      final harness = _createHarness(
        seed: 77,
        initialEnvironment: MoveAndGoEnvironment.forestTrail,
      );
      final controller = harness.controller;

      expect(controller.environment, equals(MoveAndGoEnvironment.forestTrail));
      harness.clock.advance(MoveAndGoController.initialPromptDelay);
      controller.tick();

      final seenKinds = <MoveAndGoObstacleKind>{};
      final seenDownKinds = <MoveAndGoObstacleKind>{};
      for (var i = 0; i < 40; i++) {
        final dir = controller.currentDirection;
        final kind = controller.currentObstacleKind;
        seenKinds.add(kind);
        switch (dir) {
          case MoveDirection.up:
            expect(kind, equals(MoveAndGoObstacleKind.forestLog));
          case MoveDirection.down:
            seenDownKinds.add(kind);
            expect(
              kind,
              anyOf(
                equals(MoveAndGoObstacleKind.forestBranch),
                equals(MoveAndGoObstacleKind.forestLogArch),
              ),
            );
          case MoveDirection.left:
          case MoveDirection.right:
            expect(kind, equals(MoveAndGoObstacleKind.forestBoulder));
        }

        if (controller.completedStreak ==
            MoveAndGoController.promptsPerCelebration - 1) {
          harness.clock.advance(MoveAndGoController.obstacleApproachDuration);
          controller.tick();
          harness.clock.advance(MoveAndGoController.stumbleRubDuration);
          controller.tick();
          harness.clock.advance(MoveAndGoController.jumpBackUpDuration);
          controller.tick();
        } else {
          controller.pressDirection(dir);
          harness.clock.advance(MoveAndGoController.reactionDuration);
          controller.tick();
        }
      }

      expect(
        seenDownKinds,
        containsAll(const [
          MoveAndGoObstacleKind.forestBranch,
          MoveAndGoObstacleKind.forestLogArch,
        ]),
      );
      expect(
        seenKinds,
        containsAll(const [
          MoveAndGoObstacleKind.forestLog,
          MoveAndGoObstacleKind.forestBranch,
          MoveAndGoObstacleKind.forestLogArch,
          MoveAndGoObstacleKind.forestBoulder,
        ]),
      );
    },
  );

  test(
    'cityStreet environment spawns cars, pedestrians, playful pets, cafe awnings, and traffic lights matching their directions',
    () {
      final harness = _createHarness(
        seed: 42,
        initialEnvironment: MoveAndGoEnvironment.cityStreet,
      );
      final controller = harness.controller;

      expect(controller.environment, equals(MoveAndGoEnvironment.cityStreet));
      harness.clock.advance(MoveAndGoController.initialPromptDelay);
      controller.tick();

      final seenKinds = <MoveAndGoObstacleKind>{};
      final seenDownKinds = <MoveAndGoObstacleKind>{};
      for (var i = 0; i < 40; i++) {
        final dir = controller.currentDirection;
        final kind = controller.currentObstacleKind;
        seenKinds.add(kind);
        switch (dir) {
          case MoveDirection.up:
            expect(kind, equals(MoveAndGoObstacleKind.cityPet));
          case MoveDirection.down:
            seenDownKinds.add(kind);
            expect(
              kind,
              anyOf(
                equals(MoveAndGoObstacleKind.cityAwning),
                equals(MoveAndGoObstacleKind.cityTrafficLight),
              ),
            );
          case MoveDirection.left:
          case MoveDirection.right:
            expect(
              kind,
              anyOf(
                equals(MoveAndGoObstacleKind.cityCar),
                equals(MoveAndGoObstacleKind.cityPerson),
              ),
            );
        }

        // Advance cleanly without celebrating out of cityStreet by stumbling before the 5th prompt.
        if (controller.completedStreak ==
            MoveAndGoController.promptsPerCelebration - 1) {
          harness.clock.advance(MoveAndGoController.obstacleApproachDuration);
          controller.tick();
          harness.clock.advance(MoveAndGoController.stumbleRubDuration);
          controller.tick();
          harness.clock.advance(MoveAndGoController.jumpBackUpDuration);
          controller.tick();
        } else {
          controller.pressDirection(dir);
          harness.clock.advance(MoveAndGoController.reactionDuration);
          controller.tick();
        }
      }

      expect(
        seenDownKinds,
        containsAll(const [
          MoveAndGoObstacleKind.cityAwning,
          MoveAndGoObstacleKind.cityTrafficLight,
        ]),
      );
      expect(
        seenKinds,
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
}
