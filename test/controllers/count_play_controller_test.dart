import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:playbox/activities/activity_assets.dart';
import 'package:playbox/controllers/count_play_controller.dart';
import 'package:playbox/controllers/parent_settings_controller.dart';
import 'package:playbox/ports/audio_port.dart';
import 'package:playbox/ports/clock.dart';
import 'package:playbox/ports/settings_store.dart';
import 'package:playbox/ports/voice_port.dart';

class _FakeClock implements Clock {
  _FakeClock(this._now);

  DateTime _now;

  @override
  DateTime now() => _now;

  void advance(Duration delta) {
    _now = _now.add(delta);
  }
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

class _ManualVoicePort implements VoicePort {
  final List<VoiceCue> spoken = [];
  int stopCount = 0;
  Completer<VoicePlayResult>? _inFlight;

  @override
  Future<VoicePlayResult> speak(VoiceCue cue) {
    _inFlight?.complete(VoicePlayResult.interrupted);
    spoken.add(cue);
    final completer = Completer<VoicePlayResult>();
    _inFlight = completer;
    return completer.future;
  }

  void completeCurrent([VoicePlayResult result = VoicePlayResult.completed]) {
    final current = _inFlight;
    _inFlight = null;
    current?.complete(result);
  }

  @override
  Future<void> stop() async {
    stopCount += 1;
    final current = _inFlight;
    _inFlight = null;
    current?.complete(VoicePlayResult.interrupted);
  }

  @override
  Future<void> setVolume(double volume) async {}
}

Future<void> _completePrompt(
  CountPlayController controller,
  _ManualVoicePort voice,
  _FakeClock clock,
) async {
  for (var i = 0; i < controller.targetCount; i++) {
    controller.dropPropInZone(i);
  }
  // Complete final CountNumberCue(N) -> triggers CountAffirmationCue.
  voice.completeCurrent();
  await Future<void>.delayed(Duration.zero);
  // Complete CountAffirmationCue -> schedules 900ms post-voice advance.
  voice.completeCurrent();
  await Future<void>.delayed(Duration.zero);
  clock.advance(CountPlayController.postVoiceAdvanceDelay);
  controller.tick();
}

void main() {
  test('enters with activityEntryChime and immediately speaks CountPlayPromptCue for exact target props', () async {
    final clock = _FakeClock(DateTime(2026, 12, 11, 10, 0));
    final settings = ParentSettingsController(
      settings: InMemorySettingsStore(),
      clock: clock,
    );
    addTearDown(settings.dispose);

    final audio = _RecordingAudioPort();
    final voice = _ManualVoicePort();
    final controller = CountPlayController(
      audio: audio,
      voice: voice,
      clock: clock,
      parentSettings: settings,
      random: math.Random(7),
    );
    addTearDown(controller.dispose);

    expect(controller.isSleeping, isFalse);
    expect(controller.targetCount, inInclusiveRange(1, 5));
    expect(controller.countedCount, equals(0));
    expect(controller.props, hasLength(controller.targetCount));
    expect(controller.props.every((p) => !p.isCounted), isTrue);
    expect(audio.played.map((e) => e.cue), contains(SoundCue.activityEntryChime));
    expect(voice.spoken, equals([CountPlayPromptCue(controller.targetCount)]));
    expect(controller.isSpeaking, isTrue);

    voice.completeCurrent();
    await Future<void>.delayed(Duration.zero);
    expect(controller.isSpeaking, isFalse);

    controller.replayPrompt();
    expect(voice.spoken.last, equals(CountPlayPromptCue(controller.targetCount)));
  });

  test('shuffle-bag covers 1–5 and 1–10 without 0 and rotates curated Drop Zone pairings', () async {
    final clock = _FakeClock(DateTime(2026, 12, 11, 10, 0));
    final settings = ParentSettingsController(
      settings: InMemorySettingsStore(),
      clock: clock,
    );
    addTearDown(settings.dispose);

    final audio = _RecordingAudioPort();
    final voice = _ManualVoicePort();
    final controller = CountPlayController(
      audio: audio,
      voice: voice,
      clock: clock,
      parentSettings: settings,
      initialRange: NumberRange.oneToFive,
      random: math.Random(11),
    );
    addTearDown(controller.dispose);

    final seenFive = <int>{};
    CountPlayDropZone? previousZone;
    for (var i = 0; i < 5; i++) {
      expect(controller.targetCount, inInclusiveRange(1, 5));
      seenFive.add(controller.targetCount);
      expect(
        ActivityAssets.propsForDropZone(controller.currentDropZone),
        contains(controller.currentProp),
      );
      if (previousZone != null) {
        expect(controller.currentDropZone, isNot(equals(previousZone)));
      }
      previousZone = controller.currentDropZone;
      await _completePrompt(controller, voice, clock);
    }
    expect(seenFive, equals({1, 2, 3, 4, 5}));

    // Expand live to 1–10: preserves current Prompt and draws full 1..10 bag next.
    final preservedTarget = controller.targetCount;
    controller.setNumberRange(NumberRange.oneToTen);
    expect(controller.targetCount, equals(preservedTarget));

    await _completePrompt(controller, voice, clock);
    final seenTen = <int>{};
    for (var i = 0; i < 10; i++) {
      expect(controller.targetCount, inInclusiveRange(1, 10));
      seenTen.add(controller.targetCount);
      await _completePrompt(controller, voice, clock);
    }
    expect(seenTen, equals({1, 2, 3, 4, 5, 6, 7, 8, 9, 10}));

    // Advance until target is 6..10, then narrow 1–10 -> 1–5 swaps immediately.
    while (controller.targetCount <= 5) {
      await _completePrompt(controller, voice, clock);
    }
    expect(controller.targetCount, greaterThan(5));
    controller.setNumberRange(NumberRange.oneToFive);
    expect(controller.targetCount, inInclusiveRange(1, 5));
    expect(controller.countedCount, equals(0));
    expect(voice.spoken.last, equals(CountPlayPromptCue(controller.targetCount)));
  });

  test('handles drop-in-zone counting, partial drop spring-back, tap-wiggle (no count), and tap-counted bounce', () async {
    final clock = _FakeClock(DateTime(2026, 12, 11, 10, 0));
    final settings = ParentSettingsController(
      settings: InMemorySettingsStore(),
      clock: clock,
    );
    addTearDown(settings.dispose);

    final audio = _RecordingAudioPort();
    final voice = _ManualVoicePort();
    final controller = CountPlayController(
      audio: audio,
      voice: voice,
      clock: clock,
      parentSettings: settings,
      random: math.Random(2),
    );
    addTearDown(controller.dispose);

    // Ensure targetCount >= 3 for multi-drop assertions (shuffle bag guarantees <= 2 steps).
    while (controller.targetCount < 3) {
      await _completePrompt(controller, voice, clock);
    }

    final events = <CountPlayEffectEvent>[];
    final sub = controller.effects.listen(events.add);
    addTearDown(sub.cancel);

    // Tap uncounted prop -> Playful wiggle hint, does NOT increment count.
    controller.tapUncountedProp(0);
    expect(controller.countedCount, equals(0));
    expect(controller.props[0].isCounted, isFalse);
    expect(events.last.type, equals(CountPlayEffectType.propTapWiggle));
    expect(events.last.propId, equals(0));
    expect(audio.played.last.cue, equals(SoundCue.shapeHintPop));

    // Partial drop -> spring-back effect, does NOT increment count.
    controller.partialDropProp(0);
    expect(controller.countedCount, equals(0));
    expect(events.last.type, equals(CountPlayEffectType.propSpringBack));
    expect(events.last.propId, equals(0));

    // Drop prop 0 -> increments to 1, plays activityCountPop, speaks CountNumberCue(1).
    controller.dropPropInZone(0);
    expect(controller.countedCount, equals(1));
    expect(controller.props[0].isCounted, isTrue);
    expect(controller.props[0].settledOrder, equals(0));
    expect(audio.played.last.cue, equals(SoundCue.activityCountPop));
    expect(voice.spoken.last, equals(const CountNumberCue(1)));
    expect(events.last.type, equals(CountPlayEffectType.propCounted));

    // Rapid drop prop 1 -> interrupts previous count voice and speaks CountNumberCue(2).
    controller.dropPropInZone(1);
    expect(controller.countedCount, equals(2));
    expect(voice.spoken.last, equals(const CountNumberCue(2)));

    // Tap already-counted prop 0 -> soft bounce + pop, does NOT increment count.
    controller.tapCountedProp(0);
    expect(controller.countedCount, equals(2));
    expect(events.last.type, equals(CountPlayEffectType.propCountedBounce));
    expect(events.last.propId, equals(0));
    expect(audio.played.last.cue, equals(SoundCue.activityCountPop));
  });

  test('locks input on completion, waits 900ms after VoicePlayResult.completed, and triggers 5-prompt finale', () async {
    final clock = _FakeClock(DateTime(2026, 12, 11, 10, 0));
    final settings = ParentSettingsController(
      settings: InMemorySettingsStore(),
      clock: clock,
    );
    addTearDown(settings.dispose);

    final audio = _RecordingAudioPort();
    final voice = _ManualVoicePort();
    final controller = CountPlayController(
      audio: audio,
      voice: voice,
      clock: clock,
      parentSettings: settings,
      random: math.Random(5),
    );
    addTearDown(controller.dispose);

    final events = <CountPlayEffectEvent>[];
    final sub = controller.effects.listen(events.add);
    addTearDown(sub.cancel);

    // Complete prompt 1.
    final firstTarget = controller.targetCount;
    for (var i = 0; i < firstTarget; i++) {
      controller.dropPropInZone(i);
    }
    expect(controller.isCelebrating, isTrue);
    expect(controller.isInputLocked, isTrue);
    expect(audio.played.last.cue, equals(SoundCue.activityCorrectChime));
    expect(voice.spoken.last, equals(CountNumberCue(firstTarget)));
    expect(events.last.type, equals(CountPlayEffectType.promptCelebration));
    expect(events.last.isRoundFinale, isFalse);

    // Before final CountNumberCue completes, advancing 900ms does NOT advance.
    clock.advance(CountPlayController.postVoiceAdvanceDelay);
    controller.tick();
    expect(controller.isCelebrating, isTrue);

    // Completing final CountNumberCue speaks rotating CountAffirmationCue next.
    voice.completeCurrent(VoicePlayResult.completed);
    await Future<void>.delayed(Duration.zero);
    expect(voice.spoken.last, isA<CountAffirmationCue>());

    // Before affirmation completes, advancing 900ms does NOT advance.
    clock.advance(CountPlayController.postVoiceAdvanceDelay);
    controller.tick();
    expect(controller.isCelebrating, isTrue);

    // Complete affirmation -> still waits 900ms before advancing.
    voice.completeCurrent(VoicePlayResult.completed);
    await Future<void>.delayed(Duration.zero);
    clock.advance(const Duration(milliseconds: 899));
    controller.tick();
    expect(controller.isCelebrating, isTrue);

    clock.advance(const Duration(milliseconds: 1));
    controller.tick();
    expect(controller.isCelebrating, isFalse);
    expect(controller.promptIndexInRound, equals(2));

    // Complete prompts 2, 3, 4.
    for (var p = 2; p <= 4; p++) {
      await _completePrompt(controller, voice, clock);
    }
    expect(controller.promptIndexInRound, equals(5));

    // Complete prompt 5 -> triggers finale chime + isRoundFinale celebration.
    audio.played.clear();
    events.clear();
    final fifthTarget = controller.targetCount;
    for (var i = 0; i < fifthTarget; i++) {
      controller.dropPropInZone(i);
    }
    expect(
      audio.played.map((e) => e.cue),
      containsAll([
        SoundCue.activityCountPop,
        SoundCue.activityCorrectChime,
        SoundCue.activityRoundFinaleChime,
      ]),
    );
    expect(voice.spoken.last, equals(CountNumberCue(fifthTarget)));
    expect(events.last.type, equals(CountPlayEffectType.promptCelebration));
    expect(events.last.isRoundFinale, isTrue);

    voice.completeCurrent(VoicePlayResult.completed);
    await Future<void>.delayed(Duration.zero);
    expect(voice.spoken.last, isA<CountAffirmationCue>());
    voice.completeCurrent(VoicePlayResult.completed);
    await Future<void>.delayed(Duration.zero);
    clock.advance(CountPlayController.postVoiceAdvanceDelay);
    controller.tick();
    expect(controller.promptIndexInRound, equals(1));
  });

  test('does not auto-advance if celebration voice is interrupted', () async {
    final clock = _FakeClock(DateTime(2026, 12, 11, 10, 0));
    final settings = ParentSettingsController(
      settings: InMemorySettingsStore(),
      clock: clock,
    );
    addTearDown(settings.dispose);

    final audio = _RecordingAudioPort();
    final voice = _ManualVoicePort();
    final controller = CountPlayController(
      audio: audio,
      voice: voice,
      clock: clock,
      parentSettings: settings,
      random: math.Random(1),
    );
    addTearDown(controller.dispose);

    for (var i = 0; i < controller.targetCount; i++) {
      controller.dropPropInZone(i);
    }
    expect(controller.isCelebrating, isTrue);
    expect(voice.spoken.last, equals(CountNumberCue(controller.targetCount)));

    // Interrupting final CountNumberCue does not speak affirmation or advance.
    voice.completeCurrent(VoicePlayResult.interrupted);
    await Future<void>.delayed(Duration.zero);
    expect(voice.spoken.last, isNot(isA<CountAffirmationCue>()));
    clock.advance(const Duration(seconds: 5));
    controller.tick();
    expect(controller.isCelebrating, isTrue);

    // Interrupting CountAffirmationCue also does not advance.
    final controller2 = CountPlayController(
      audio: audio,
      voice: voice,
      clock: clock,
      parentSettings: settings,
      random: math.Random(2),
    );
    addTearDown(controller2.dispose);
    for (var i = 0; i < controller2.targetCount; i++) {
      controller2.dropPropInZone(i);
    }
    voice.completeCurrent(VoicePlayResult.completed);
    await Future<void>.delayed(Duration.zero);
    expect(voice.spoken.last, isA<CountAffirmationCue>());

    voice.completeCurrent(VoicePlayResult.interrupted);
    await Future<void>.delayed(Duration.zero);
    clock.advance(const Duration(seconds: 5));
    controller2.tick();
    expect(controller2.isCelebrating, isTrue);
  });

  test('unavailable final count and affirmation voice still advance after 900ms without deadlocking', () async {
    final clock = _FakeClock(DateTime(2026, 12, 11, 10, 0));
    final settings = ParentSettingsController(
      settings: InMemorySettingsStore(),
      clock: clock,
    );
    addTearDown(settings.dispose);

    final audio = _RecordingAudioPort();
    final voice = _ManualVoicePort();
    final controller = CountPlayController(
      audio: audio,
      voice: voice,
      clock: clock,
      parentSettings: settings,
      random: math.Random(5),
    );
    addTearDown(controller.dispose);

    final firstTarget = controller.targetCount;
    for (var i = 0; i < firstTarget; i++) {
      controller.dropPropInZone(i);
    }
    expect(controller.isCelebrating, isTrue);
    expect(voice.spoken.last, equals(CountNumberCue(firstTarget)));

    voice.completeCurrent(VoicePlayResult.unavailable);
    await Future<void>.delayed(Duration.zero);
    expect(voice.spoken.last, isA<CountAffirmationCue>());

    voice.completeCurrent(VoicePlayResult.unavailable);
    await Future<void>.delayed(Duration.zero);

    clock.advance(const Duration(milliseconds: 899));
    controller.tick();
    expect(controller.isCelebrating, isTrue);

    clock.advance(const Duration(milliseconds: 1));
    controller.tick();
    expect(controller.isCelebrating, isFalse);
    expect(controller.promptIndexInRound, equals(2));
  });

  test('playEntryChime: false skips entry and Wind-Down chimes on construction', () {
    final clock = _FakeClock(DateTime(2026, 12, 11, 10, 0));
    final settings = ParentSettingsController(
      settings: InMemorySettingsStore(),
      clock: clock,
    );
    addTearDown(settings.dispose);

    final audio = _RecordingAudioPort();
    final voice = _ManualVoicePort();
    final awake = CountPlayController(
      audio: audio,
      voice: voice,
      clock: clock,
      parentSettings: settings,
      playEntryChime: false,
      random: math.Random(1),
    );
    addTearDown(awake.dispose);
    expect(audio.played, isEmpty);

    settings.triggerWindDownNow();
    audio.played.clear();
    final sleeping = CountPlayController(
      audio: audio,
      voice: voice,
      clock: clock,
      parentSettings: settings,
      playEntryChime: false,
      random: math.Random(2),
    );
    addTearDown(sleeping.dispose);
    expect(audio.played, isEmpty);
    expect(sleeping.isSleeping, isTrue);
  });

  test('gentle idle nudge repeats prompt then wiggles uncounted prop, and Quiet Mode skips spoken repeat', () async {
    final clock = _FakeClock(DateTime(2026, 12, 11, 10, 0));
    final settings = ParentSettingsController(
      settings: InMemorySettingsStore(),
      clock: clock,
    );
    addTearDown(settings.dispose);

    final audio = _RecordingAudioPort();
    final voice = _ManualVoicePort();
    final controller = CountPlayController(
      audio: audio,
      voice: voice,
      clock: clock,
      parentSettings: settings,
      random: math.Random(3),
    );
    addTearDown(controller.dispose);

    final events = <CountPlayEffectEvent>[];
    final sub = controller.effects.listen(events.add);
    addTearDown(sub.cancel);

    voice.completeCurrent();
    await Future<void>.delayed(Duration.zero);

    // Stage 1 (~7s): spoken prompt repeat.
    final spokenBefore = voice.spoken.length;
    clock.advance(CountPlayController.idlePromptRepeatDelay);
    controller.tick();
    expect(voice.spoken.length, equals(spokenBefore + 1));
    expect(voice.spoken.last, equals(CountPlayPromptCue(controller.targetCount)));

    voice.completeCurrent();
    await Future<void>.delayed(Duration.zero);

    // Stage 2 (~7s later): visual wiggle on an uncounted prop, then quiet.
    clock.advance(CountPlayController.idleWiggleHintDelay);
    controller.tick();
    expect(events.last.type, equals(CountPlayEffectType.idleNudgeWiggle));
    expect(events.last.propId, equals(0));

    // Further stillness stays quiet.
    final spokenAfterStage2 = voice.spoken.length;
    final eventsAfterStage2 = events.length;
    clock.advance(const Duration(seconds: 30));
    controller.tick();
    expect(voice.spoken.length, equals(spokenAfterStage2));
    expect(events.length, equals(eventsAfterStage2));

    // Enable Quiet Mode, reset activity with a tap, verify spoken repeat is skipped.
    settings.setQuietMode(true);
    controller.tapUncountedProp(0);
    final spokenInQuiet = voice.spoken.length;

    clock.advance(CountPlayController.idlePromptRepeatDelay);
    controller.tick();
    expect(voice.spoken.length, equals(spokenInQuiet));

    clock.advance(CountPlayController.idleWiggleHintDelay);
    controller.tick();
    expect(events.last.type, equals(CountPlayEffectType.idleNudgeWiggle));

    // Quiet Mode marks count & celebration effects subdued.
    for (var i = 0; i < controller.targetCount; i++) {
      controller.dropPropInZone(i);
    }
    expect(events.last.type, equals(CountPlayEffectType.promptCelebration));
    expect(events.last.subdued, isTrue);
  });

  test('supports pause and resume without leaking voice or timers', () async {
    final clock = _FakeClock(DateTime(2026, 12, 11, 10, 0));
    final settings = ParentSettingsController(
      settings: InMemorySettingsStore(),
      clock: clock,
    );
    addTearDown(settings.dispose);

    final audio = _RecordingAudioPort();
    final voice = _ManualVoicePort();
    final controller = CountPlayController(
      audio: audio,
      voice: voice,
      clock: clock,
      parentSettings: settings,
      random: math.Random(4),
    );
    addTearDown(controller.dispose);

    controller.pause();
    expect(controller.isPaused, isTrue);
    expect(controller.isInputLocked, isTrue);
    expect(voice.stopCount, greaterThanOrEqualTo(1));

    // Drops ignored while paused.
    controller.dropPropInZone(0);
    expect(controller.countedCount, equals(0));

    // Idle nudge does not fire while paused.
    final spokenWhilePaused = voice.spoken.length;
    clock.advance(const Duration(seconds: 20));
    controller.tick();
    expect(voice.spoken.length, equals(spokenWhilePaused));

    controller.resume();
    expect(controller.isPaused, isFalse);
    expect(controller.isInputLocked, isFalse);
    controller.dropPropInZone(0);
    expect(controller.countedCount, equals(1));
  });

  test('Wind-Down scheduled timer finishes active prompt with 15s inactivity fallback, immediate sleeps now, and Wake Up starts fresh', () async {
    final clock = _FakeClock(DateTime(2026, 12, 11, 20, 0));
    final settings = ParentSettingsController(
      settings: InMemorySettingsStore(),
      clock: clock,
    );
    addTearDown(settings.dispose);

    final audio = _RecordingAudioPort();
    final voice = _ManualVoicePort();
    final controller = CountPlayController(
      audio: audio,
      voice: voice,
      clock: clock,
      parentSettings: settings,
      random: math.Random(9),
    );
    addTearDown(controller.dispose);

    // Schedule Wind-Down and let it expire.
    settings.startWindDown(const Duration(minutes: 1));
    clock.advance(const Duration(minutes: 1));
    settings.tick();

    expect(controller.isWindDownPending, isTrue);
    expect(controller.isSleeping, isFalse);

    // Activity resets the 15s inactivity fallback.
    clock.advance(const Duration(seconds: 10));
    controller.tick();
    expect(controller.isSleeping, isFalse);

    controller.partialDropProp(0);
    clock.advance(const Duration(seconds: 10));
    controller.tick();
    expect(controller.isSleeping, isFalse);

    // Complete the active prompt -> sleeps after celebration + 900ms post-voice.
    await _completePrompt(controller, voice, clock);
    expect(controller.isSleeping, isTrue);
    expect(controller.isWindDownPending, isFalse);

    // Wake Up -> plays entry chime, clears partial state, starts fresh prompt.
    audio.played.clear();
    settings.wakeUp();
    expect(controller.isSleeping, isFalse);
    expect(controller.countedCount, equals(0));
    expect(controller.promptIndexInRound, equals(1));
    expect(audio.played.map((e) => e.cue), contains(SoundCue.activityEntryChime));
    expect(voice.spoken.last, equals(CountPlayPromptCue(controller.targetCount)));

    // Scheduled Wind-Down inactivity fallback (15s without interaction) sleeps cleanly.
    settings.startWindDown(const Duration(seconds: 30));
    clock.advance(const Duration(seconds: 30));
    settings.tick();
    expect(controller.isWindDownPending, isTrue);

    clock.advance(CountPlayController.windDownInactivityFallback);
    controller.tick();
    expect(controller.isSleeping, isTrue);

    // Wake up again, then trigger immediate "Sleep Now" -> sleeps immediately.
    settings.wakeUp();
    expect(controller.isSleeping, isFalse);
    settings.triggerWindDownNow();
    expect(controller.isSleeping, isTrue);
    expect(voice.stopCount, greaterThanOrEqualTo(1));
  });

  test('entering during active Wind-Down plays windDownChime and sleeps immediately without speaking', () {
    final clock = _FakeClock(DateTime(2026, 12, 11, 20, 30));
    final settings = ParentSettingsController(
      settings: InMemorySettingsStore(),
      clock: clock,
    );
    addTearDown(settings.dispose);
    settings.triggerWindDownNow();

    final audio = _RecordingAudioPort();
    final voice = _ManualVoicePort();
    final controller = CountPlayController(
      audio: audio,
      voice: voice,
      clock: clock,
      parentSettings: settings,
      random: math.Random(6),
    );
    addTearDown(controller.dispose);

    expect(controller.isSleeping, isTrue);
    expect(audio.played.map((e) => e.cue), equals([SoundCue.windDownChime]));
    expect(voice.spoken, isEmpty);
  });
}
