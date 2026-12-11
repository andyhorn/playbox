import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:playbox/activities/activity_assets.dart';
import 'package:playbox/controllers/find_activity_controller.dart';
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
    stopCount++;
    final current = _inFlight;
    _inFlight = null;
    current?.complete(VoicePlayResult.interrupted);
  }

  @override
  Future<void> setVolume(double volume) async {}
}

Future<void> _flushMicrotasks() async {
  await Future<void>.delayed(Duration.zero);
}

void main() {
  late _FakeClock clock;
  late ParentSettingsController settings;
  late _RecordingAudioPort audio;
  late _ManualVoicePort voice;

  setUp(() {
    clock = _FakeClock(DateTime(2026, 12, 11, 10, 0));
    settings = ParentSettingsController(
      settings: InMemorySettingsStore(),
      clock: clock,
    );
    audio = _RecordingAudioPort();
    voice = _ManualVoicePort();
  });

  tearDown(() {
    settings.dispose();
  });

  FindActivityController createController({
    FindActivityMode mode = FindActivityMode.letters,
    LetterCase letterCase = LetterCase.uppercase,
    LetterPromptMode promptMode = LetterPromptMode.letterName,
    NumberRange numberRange = NumberRange.oneToFive,
    int seed = 42,
    bool autoStart = true,
    bool playEntryChime = true,
  }) {
    return FindActivityController(
      mode: mode,
      audio: audio,
      voice: voice,
      clock: clock,
      parentSettings: settings,
      initialLetterCase: letterCase,
      initialLetterPromptMode: promptMode,
      initialNumberRange: numberRange,
      random: math.Random(seed),
      autoStart: autoStart,
      playEntryChime: playEntryChime,
    );
  }

  Future<void> solveCurrentPrompt(FindActivityController controller) async {
    clock.advance(const Duration(milliseconds: 400));
    expect(controller.tapTile(controller.targetKey), isTrue);
    voice.completeCurrent();
    await _flushMicrotasks();
    controller.tick(0.95);
    voice.completeCurrent();
    await _flushMicrotasks();
  }

  test('entering Letter Find plays entry chime, speaks first prompt, and presents 3 distinct tiles', () {
    final controller = createController();
    addTearDown(controller.dispose);

    expect(audio.played.map((e) => e.cue), equals([SoundCue.activityEntryChime]));
    expect(controller.phase, equals(FindActivityPhase.prompting));
    expect(controller.choices, hasLength(3));
    expect(controller.choices.map((t) => t.key).toSet(), hasLength(3));
    expect(controller.choices.where((t) => t.isTarget), hasLength(1));
    expect(
      voice.spoken,
      equals([LetterNamePromptCue(controller.targetKey)]),
    );
    expect(controller.isSpeaking, isTrue);
  });

  test('entering during active Wind-Down plays windDownChime and sleeps immediately without speaking', () {
    settings.triggerWindDownNow();
    final controller = createController();
    addTearDown(controller.dispose);

    expect(controller.isSleeping, isTrue);
    expect(audio.played.map((e) => e.cue), equals([SoundCue.windDownChime]));
    expect(voice.spoken, isEmpty);
  });

  test('shuffle-bag cycles all 26 A-Z letters without repeating and avoids back-to-back refill repeats', () async {
    final controller = createController(seed: 7);
    addTearDown(controller.dispose);
    voice.completeCurrent();
    await _flushMicrotasks();

    final firstCycle = <String>[];
    for (var i = 0; i < 26; i++) {
      firstCycle.add(controller.targetKey);
      await solveCurrentPrompt(controller);
    }

    expect(firstCycle.toSet(), hasLength(26));
    expect(firstCycle.toSet(), equals(FindActivityController.alphabet.toSet()));

    // First target of second bag must not match the last target of the first bag.
    final firstOfSecondCycle = controller.targetKey;
    expect(firstOfSecondCycle, isNot(equals(firstCycle.last)));
  });

  test('mirror-safe distractors never pair B/D, P/Q, M/W in Letter Find or 6/9 in Number Find', () async {
    final letterController = createController(seed: 99);
    addTearDown(letterController.dispose);
    voice.completeCurrent();
    await _flushMicrotasks();

    for (var i = 0; i < 60; i++) {
      final keys = letterController.choices.map((c) => c.key).toSet();
      expect(keys, hasLength(3));
      expect(keys.containsAll(const {'B', 'D'}), isFalse);
      expect(keys.containsAll(const {'P', 'Q'}), isFalse);
      expect(keys.containsAll(const {'M', 'W'}), isFalse);
      await solveCurrentPrompt(letterController);
    }

    final numberController = createController(
      mode: FindActivityMode.numbers,
      numberRange: NumberRange.oneToTen,
      seed: 123,
    );
    addTearDown(numberController.dispose);
    voice.completeCurrent();
    await _flushMicrotasks();

    for (var i = 0; i < 40; i++) {
      final keys = numberController.choices.map((c) => c.key).toSet();
      expect(keys, hasLength(3));
      expect(keys.containsAll(const {'6', '9'}), isFalse);
      await solveCurrentPrompt(numberController);
    }
  });

  test('350ms bounce debounce ignores rapid micro-taps and accepts taps at >= 350ms', () {
    final controller = createController();
    addTearDown(controller.dispose);
    final distractor =
        controller.choices.firstWhere((tile) => !tile.isTarget).key;

    expect(controller.tapTile(distractor), isFalse);
    expect(controller.missCount, equals(1));

    // Tap at 349ms is debounced.
    clock.advance(const Duration(milliseconds: 349));
    expect(controller.tapTile(distractor), isFalse);
    expect(controller.missCount, equals(1));

    // Tap at +1ms (total 350ms) is accepted.
    clock.advance(const Duration(milliseconds: 1));
    expect(controller.tapTile(distractor), isFalse);
    expect(controller.missCount, equals(2));
  });

  test('progressive misses emit wobble, wrong plunk, prompt repeat, and escalate spotlight 0 -> 1 -> 2', () async {
    final controller = createController();
    addTearDown(controller.dispose);
    final effects = <FindActivityEffect>[];
    final sub = controller.effects.listen(effects.add);
    addTearDown(sub.cancel);

    final distractor =
        controller.choices.firstWhere((tile) => !tile.isTarget).key;
    final target = controller.targetKey;
    audio.played.clear();
    voice.spoken.clear();

    // Miss 1: plunk + wobble + calm repeat, spotlight remains 0.
    controller.tapTile(distractor);
    await _flushMicrotasks();
    expect(controller.missCount, equals(1));
    expect(controller.spotlightLevel, equals(0));
    expect(audio.played.last.cue, equals(SoundCue.activityWrongPlunk));
    expect(voice.spoken.last, equals(LetterNamePromptCue(target)));
    expect(effects.last, isA<TileMissWobbleEffect>());
    expect((effects.last as TileMissWobbleEffect).missCount, equals(1));

    // Miss 2: spotlight escalates to 1 (target glows).
    clock.advance(const Duration(milliseconds: 400));
    controller.tapTile(distractor);
    await _flushMicrotasks();
    expect(controller.missCount, equals(2));
    expect(controller.spotlightLevel, equals(1));

    // Miss 3: spotlight escalates to 2 (wrong tiles dim).
    clock.advance(const Duration(milliseconds: 400));
    controller.tapTile(distractor);
    await _flushMicrotasks();
    expect(controller.missCount, equals(3));
    expect(controller.spotlightLevel, equals(2));
  });

  test('success locks inputs, reveals anchor, speaks reinforcement, and advances 900ms post-voice only when completed', () async {
    final controller = createController();
    addTearDown(controller.dispose);
    final effects = <FindActivityEffect>[];
    final sub = controller.effects.listen(effects.add);
    addTearDown(sub.cancel);

    final firstTarget = controller.targetKey;
    final expectedAnchor = ActivityAssets.anchorForLetter(firstTarget);
    audio.played.clear();
    voice.spoken.clear();

    expect(controller.tapTile(firstTarget), isTrue);
    await _flushMicrotasks();

    expect(controller.phase, equals(FindActivityPhase.celebrating));
    expect(controller.isInputLocked, isTrue);
    expect(controller.revealedAnchor, equals(expectedAnchor));
    expect(audio.played.map((e) => e.cue), contains(SoundCue.activityCorrectChime));
    expect(voice.spoken.last, equals(LetterReinforcementCue(firstTarget)));
    expect(
      effects.whereType<TargetSuccessEffect>().single.anchor,
      equals(expectedAnchor),
    );

    // Taps are ignored while celebrating.
    clock.advance(const Duration(milliseconds: 500));
    expect(controller.tapTile(firstTarget), isFalse);

    // Waiting while voice is still playing does not advance.
    controller.tick(2.0);
    expect(controller.phase, equals(FindActivityPhase.celebrating));

    // Completing voice starts the 900ms countdown.
    voice.completeCurrent(VoicePlayResult.completed);
    await _flushMicrotasks();

    controller.tick(0.85);
    expect(controller.phase, equals(FindActivityPhase.celebrating));

    controller.tick(0.06);
    expect(controller.phase, equals(FindActivityPhase.prompting));
    expect(controller.targetKey, isNot(equals(firstTarget)));
    expect(controller.revealedAnchor, isNull);
  });

  test('interrupted reinforcement voice does NOT trigger 900ms auto-advance', () async {
    final controller = createController();
    addTearDown(controller.dispose);

    expect(controller.tapTile(controller.targetKey), isTrue);
    await _flushMicrotasks();

    voice.completeCurrent(VoicePlayResult.interrupted);
    await _flushMicrotasks();

    controller.tick(2.0);
    expect(controller.phase, equals(FindActivityPhase.celebrating));
  });

  test('unavailable reinforcement voice still triggers 900ms auto-advance without deadlocking', () async {
    final controller = createController();
    addTearDown(controller.dispose);
    final firstTarget = controller.targetKey;

    expect(controller.tapTile(firstTarget), isTrue);
    await _flushMicrotasks();
    expect(controller.phase, equals(FindActivityPhase.celebrating));

    voice.completeCurrent(VoicePlayResult.unavailable);
    await _flushMicrotasks();

    controller.tick(0.85);
    expect(controller.phase, equals(FindActivityPhase.celebrating));

    controller.tick(0.06);
    expect(controller.phase, equals(FindActivityPhase.prompting));
    expect(controller.targetKey, isNot(equals(firstTarget)));
  });

  test('playEntryChime: false skips entry and Wind-Down chimes on enter', () {
    final awake = createController(playEntryChime: false);
    addTearDown(awake.dispose);
    expect(audio.played, isEmpty);

    settings.triggerWindDownNow();
    final sleeping = createController(playEntryChime: false);
    addTearDown(sleeping.dispose);
    expect(audio.played, isEmpty);
    expect(sleeping.isSleeping, isTrue);
  });

  test('waking up from Wind-Down while paused speaks fresh prompt on resume', () async {
    settings.triggerWindDownNow();
    final controller = createController();
    addTearDown(controller.dispose);
    expect(controller.isSleeping, isTrue);

    controller.pause();
    voice.spoken.clear();

    settings.wakeUp();
    expect(controller.isSleeping, isFalse);
    expect(controller.phase, equals(FindActivityPhase.prompting));
    // Must not speak while Parent Corner is still open.
    expect(voice.spoken, isEmpty);

    controller.resume();
    expect(voice.spoken, equals([LetterNamePromptCue(controller.targetKey)]));
  });

  test('every 5th prompt triggers mini-round finale chime and star shower before continuing seamlessly', () async {
    final controller = createController(seed: 12);
    addTearDown(controller.dispose);
    final effects = <FindActivityEffect>[];
    final sub = controller.effects.listen(effects.add);
    addTearDown(sub.cancel);

    voice.completeCurrent();
    await _flushMicrotasks();

    // Prompts 1-4: no finale.
    for (var i = 1; i <= 4; i++) {
      expect(controller.promptNumberInRound, equals(i));
      await solveCurrentPrompt(controller);
    }
    expect(
      audio.played.where((e) => e.cue == SoundCue.activityRoundFinaleChime),
      isEmpty,
    );
    expect(
      effects.whereType<TargetSuccessEffect>().where((e) => e.isFinale),
      isEmpty,
    );

    // Prompt 5: triggers finale!
    expect(controller.promptNumberInRound, equals(5));
    clock.advance(const Duration(milliseconds: 400));
    expect(controller.tapTile(controller.targetKey), isTrue);
    await _flushMicrotasks();

    expect(
      audio.played.where((e) => e.cue == SoundCue.activityRoundFinaleChime),
      hasLength(1),
    );
    expect(
      effects.whereType<TargetSuccessEffect>().last.isFinale,
      isTrue,
    );

    // Completes and rolls over seamlessly to Prompt 1 of the next mini-round.
    voice.completeCurrent();
    await _flushMicrotasks();
    controller.tick(0.95);
    expect(controller.promptNumberInRound, equals(1));
    expect(controller.phase, equals(FindActivityPhase.prompting));
  });

  test('gentle idle nudge repeats prompt once at 7s, pulses target once at +7s, then stays quiet', () async {
    final controller = createController();
    addTearDown(controller.dispose);
    final effects = <FindActivityEffect>[];
    final sub = controller.effects.listen(effects.add);
    addTearDown(sub.cancel);

    // Finish entry prompt speech.
    voice.completeCurrent();
    await _flushMicrotasks();
    voice.spoken.clear();

    // At 7s idle -> calm spoken repeat.
    controller.tick(7.0);
    expect(voice.spoken, equals([LetterNamePromptCue(controller.targetKey)]));
    expect(effects.whereType<TargetIdlePulseEffect>(), isEmpty);

    // Complete spoken repeat.
    voice.completeCurrent();
    await _flushMicrotasks();

    // At +7s idle -> visual target pulse once.
    controller.tick(7.0);
    await _flushMicrotasks();
    expect(effects.whereType<TargetIdlePulseEffect>(), hasLength(1));
    expect(
      effects.whereType<TargetIdlePulseEffect>().single.targetKey,
      equals(controller.targetKey),
    );

    // Further idle stays quiet (no more speech or pulses).
    voice.spoken.clear();
    controller.tick(20.0);
    await _flushMicrotasks();
    expect(voice.spoken, isEmpty);
    expect(effects.whereType<TargetIdlePulseEffect>(), hasLength(1));
  });

  test('Quiet Mode idle nudge is visual-only (skips spoken prompt repeat)', () async {
    settings.setQuietMode(true);
    final controller = createController();
    addTearDown(controller.dispose);
    final effects = <FindActivityEffect>[];
    final sub = controller.effects.listen(effects.add);
    addTearDown(sub.cancel);

    voice.completeCurrent();
    await _flushMicrotasks();
    voice.spoken.clear();

    controller.tick(7.0);
    await _flushMicrotasks();
    expect(voice.spoken, isEmpty);
    expect(effects.whereType<TargetIdlePulseEffect>(), hasLength(1));

    // Stays quiet afterwards.
    controller.tick(14.0);
    await _flushMicrotasks();
    expect(voice.spoken, isEmpty);
    expect(effects.whereType<TargetIdlePulseEffect>(), hasLength(1));
  });

  test('scheduled Wind-Down finishes active prompt before sleeping, and wakes cleanly to a fresh prompt', () async {
    final controller = createController();
    addTearDown(controller.dispose);
    voice.completeCurrent();
    await _flushMicrotasks();

    settings.startWindDown(const Duration(seconds: 5));
    clock.advance(const Duration(seconds: 6));
    settings.tick();

    // Scheduled expiry keeps the active prompt playable until solved.
    expect(settings.windDownActive, isTrue);
    expect(controller.isSleeping, isFalse);
    expect(controller.isPendingWindDownSleep, isTrue);

    // Child solves active prompt -> celebration finishes -> enters sleep instead of next prompt.
    clock.advance(const Duration(milliseconds: 400));
    expect(controller.tapTile(controller.targetKey), isTrue);
    voice.completeCurrent();
    await _flushMicrotasks();
    controller.tick(0.95);

    expect(controller.isSleeping, isTrue);
    expect(controller.phase, equals(FindActivityPhase.sleeping));

    // Sleeping taps alternate windDownYawn / windDownChime with zero speech.
    audio.played.clear();
    voice.spoken.clear();
    controller.handleSleepyTap();
    controller.handleSleepyTap();
    expect(
      audio.played.map((e) => e.cue),
      equals([SoundCue.windDownYawn, SoundCue.windDownChime]),
    );
    expect(voice.spoken, isEmpty);

    // Wake Up plays activityEntryChime and starts a fresh prompt.
    audio.played.clear();
    settings.wakeUp();
    expect(controller.isSleeping, isFalse);
    expect(controller.phase, equals(FindActivityPhase.prompting));
    expect(audio.played.map((e) => e.cue), equals([SoundCue.activityEntryChime]));
    expect(voice.spoken, equals([LetterNamePromptCue(controller.targetKey)]));
  });

  test('scheduled Wind-Down sleeps after 15s inactivity fallback and resets fallback timer on taps', () async {
    final controller = createController();
    addTearDown(controller.dispose);
    voice.completeCurrent();
    await _flushMicrotasks();

    settings.startWindDown(const Duration(seconds: 5));
    clock.advance(const Duration(seconds: 6));
    settings.tick();
    expect(controller.isSleeping, isFalse);

    // 10s of inactivity -> still awake; tapping a distractor resets the 15s fallback.
    controller.tick(10.0);
    expect(controller.isSleeping, isFalse);
    final distractor =
        controller.choices.firstWhere((tile) => !tile.isTarget).key;
    clock.advance(const Duration(milliseconds: 400));
    controller.tapTile(distractor);
    voice.completeCurrent();
    await _flushMicrotasks();

    // Another 10s -> still awake because the tap reset the grace timer.
    controller.tick(10.0);
    expect(controller.isSleeping, isFalse);

    // +5s (15s since last tap) -> falls asleep.
    controller.tick(5.0);
    expect(controller.isSleeping, isTrue);
  });

  test('immediate Sleep Now sleeps immediately and stops in-flight voice', () {
    final controller = createController();
    addTearDown(controller.dispose);

    final stopsBefore = voice.stopCount;
    settings.triggerWindDownNow();

    expect(controller.isSleeping, isTrue);
    expect(voice.stopCount, greaterThan(stopsBefore));
  });

  test('live settings hooks update LetterCase in place, apply LetterPromptMode on replay, and pause/resume cleanly', () async {
    final controller = createController();
    addTearDown(controller.dispose);
    final originalTarget = controller.targetKey;
    voice.completeCurrent();
    await _flushMicrotasks();

    // LetterCase live update preserves target & choices.
    controller.setLetterCase(LetterCase.upperAndLower);
    expect(controller.targetKey, equals(originalTarget));
    expect(
      controller.choices.firstWhere((c) => c.isTarget).displayLabel,
      equals('${originalTarget.toUpperCase()}${originalTarget.toLowerCase()}'),
    );

    controller.setLetterCase(LetterCase.lowercase);
    expect(
      controller.choices.firstWhere((c) => c.isTarget).displayLabel,
      equals(originalTarget.toLowerCase()),
    );

    // LetterPromptMode applies immediately on Speaker replay.
    voice.spoken.clear();
    controller.setLetterPromptMode(LetterPromptMode.phonicsSound);
    controller.replayPrompt();
    expect(voice.spoken, equals([LetterPhonicsPromptCue(originalTarget)]));

    // Pause stops voice and freezes idle timers until resume.
    final stopsBefore = voice.stopCount;
    controller.pause();
    expect(controller.isPaused, isTrue);
    expect(voice.stopCount, greaterThan(stopsBefore));
    voice.spoken.clear();
    controller.tick(15.0);
    expect(voice.spoken, isEmpty);

    controller.resume();
    expect(controller.isPaused, isFalse);
  });
}
