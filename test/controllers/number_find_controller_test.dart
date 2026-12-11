import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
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
    NumberRange numberRange = NumberRange.oneToFive,
    int seed = 42,
    bool autoStart = true,
  }) {
    return FindActivityController(
      mode: FindActivityMode.numbers,
      audio: audio,
      voice: voice,
      clock: clock,
      parentSettings: settings,
      initialNumberRange: numberRange,
      random: math.Random(seed),
      autoStart: autoStart,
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

  test('entering Number Find defaults to 1-5 (excluding 0), plays entry chime, and speaks NumberFindPromptCue', () {
    final controller = createController();
    addTearDown(controller.dispose);

    expect(controller.mode, equals(FindActivityMode.numbers));
    expect(controller.numberRange, equals(NumberRange.oneToFive));
    expect(audio.played.map((e) => e.cue), equals([SoundCue.activityEntryChime]));
    expect(controller.phase, equals(FindActivityPhase.prompting));
    expect(controller.choices, hasLength(3));
    expect(controller.choices.map((t) => t.key).toSet(), hasLength(3));
    expect(controller.choices.where((t) => t.isTarget), hasLength(1));

    for (final choice in controller.choices) {
      final value = int.parse(choice.key);
      expect(value, inInclusiveRange(1, 5));
      expect(choice.key, isNot(equals('0')));
      expect(choice.displayLabel, equals(choice.key));
    }

    final targetNum = int.parse(controller.targetKey);
    expect(voice.spoken, equals([NumberFindPromptCue(targetNum)]));
    expect(controller.isSpeaking, isTrue);
  });

  test('1-5 shuffle-bag cycles all 5 numerals without repeating, excludes 0, and avoids back-to-back refill repeats', () async {
    final controller = createController(seed: 7);
    addTearDown(controller.dispose);
    voice.completeCurrent();
    await _flushMicrotasks();

    final firstCycle = <String>[];
    for (var i = 0; i < 5; i++) {
      final keys = controller.choices.map((c) => c.key).toSet();
      expect(keys, hasLength(3));
      expect(keys, isNot(contains('0')));
      for (final key in keys) {
        expect(int.parse(key), inInclusiveRange(1, 5));
      }
      firstCycle.add(controller.targetKey);
      await solveCurrentPrompt(controller);
    }

    expect(firstCycle.toSet(), equals({'1', '2', '3', '4', '5'}));
    expect(controller.targetKey, isNot(equals(firstCycle.last)));
  });

  test('1-10 expanded shuffle-bag cycles all 10 numerals without repeating, excludes 0, and avoids back-to-back refill repeats', () async {
    final controller = createController(
      numberRange: NumberRange.oneToTen,
      seed: 19,
    );
    addTearDown(controller.dispose);
    voice.completeCurrent();
    await _flushMicrotasks();

    final firstCycle = <String>[];
    for (var i = 0; i < 10; i++) {
      final keys = controller.choices.map((c) => c.key).toSet();
      expect(keys, hasLength(3));
      expect(keys, isNot(contains('0')));
      for (final key in keys) {
        expect(int.parse(key), inInclusiveRange(1, 10));
      }
      firstCycle.add(controller.targetKey);
      await solveCurrentPrompt(controller);
    }

    expect(
      firstCycle.toSet(),
      equals({'1', '2', '3', '4', '5', '6', '7', '8', '9', '10'}),
    );
    expect(controller.targetKey, isNot(equals(firstCycle.last)));
  });

  test('mirror-safe distractors never pair 6 and 9 together on screen in 1-10 mode', () async {
    final controller = createController(
      numberRange: NumberRange.oneToTen,
      seed: 101,
    );
    addTearDown(controller.dispose);
    voice.completeCurrent();
    await _flushMicrotasks();

    var sawSix = false;
    var sawNine = false;
    for (var i = 0; i < 60; i++) {
      final keys = controller.choices.map((c) => c.key).toSet();
      expect(keys, hasLength(3));
      expect(keys, isNot(contains('0')));
      expect(keys.containsAll(const {'6', '9'}), isFalse);
      if (controller.targetKey == '6') sawSix = true;
      if (controller.targetKey == '9') sawNine = true;
      await solveCurrentPrompt(controller);
    }
    expect(sawSix, isTrue);
    expect(sawNine, isTrue);
  });

  test('setNumberRange expanding 1-5 to 1-10 preserves active prompt and draws future prompts from 1-10', () async {
    final controller = createController(
      numberRange: NumberRange.oneToFive,
      seed: 5,
    );
    addTearDown(controller.dispose);
    voice.completeCurrent();
    await _flushMicrotasks();

    final originalTarget = controller.targetKey;
    final originalKeys = controller.choices.map((c) => c.key).toList();
    voice.spoken.clear();

    controller.setNumberRange(NumberRange.oneToTen);
    expect(controller.numberRange, equals(NumberRange.oneToTen));
    expect(controller.targetKey, equals(originalTarget));
    expect(controller.choices.map((c) => c.key).toList(), equals(originalKeys));
    expect(voice.spoken, isEmpty);

    // Solving subsequent prompts draws from the expanded 1-10 pool.
    final seenTargets = <int>{};
    for (var i = 0; i < 12; i++) {
      await solveCurrentPrompt(controller);
      seenTargets.add(int.parse(controller.targetKey));
    }
    expect(seenTargets.any((n) => n >= 6), isTrue);
  });

  test('setNumberRange narrowing 1-10 to 1-5 swaps immediately only when an on-screen tile is > 5', () async {
    final controller = createController(
      numberRange: NumberRange.oneToTen,
      seed: 23,
    );
    addTearDown(controller.dispose);
    voice.completeCurrent();
    await _flushMicrotasks();

    // Advance until we land on a prompt with at least one 6-10 tile on screen.
    var safety = 0;
    while (!controller.choices.any((t) => int.parse(t.key) > 5) &&
        safety < 20) {
      await solveCurrentPrompt(controller);
      safety++;
    }
    expect(controller.choices.any((t) => int.parse(t.key) > 5), isTrue);

    voice.spoken.clear();
    controller.setNumberRange(NumberRange.oneToFive);
    expect(controller.numberRange, equals(NumberRange.oneToFive));
    for (final tile in controller.choices) {
      expect(int.parse(tile.key), inInclusiveRange(1, 5));
    }
    expect(
      voice.spoken,
      equals([NumberFindPromptCue(int.parse(controller.targetKey))]),
    );
  });

  test('setNumberRange narrowing while paused swaps tiles and defers spoken prompt until resume', () async {
    final controller = createController(
      numberRange: NumberRange.oneToTen,
      seed: 31,
    );
    addTearDown(controller.dispose);
    voice.completeCurrent();
    await _flushMicrotasks();

    var safety = 0;
    while (!controller.choices.any((t) => int.parse(t.key) > 5) &&
        safety < 20) {
      await solveCurrentPrompt(controller);
      safety++;
    }
    expect(controller.choices.any((t) => int.parse(t.key) > 5), isTrue);

    controller.pause();
    voice.spoken.clear();

    controller.setNumberRange(NumberRange.oneToFive);
    for (final tile in controller.choices) {
      expect(int.parse(tile.key), inInclusiveRange(1, 5));
    }
    // Must not speak while Parent Corner is open (paused).
    expect(voice.spoken, isEmpty);

    controller.resume();
    expect(
      voice.spoken,
      equals([NumberFindPromptCue(int.parse(controller.targetKey))]),
    );
  });

  test('setNumberRange narrowing 1-10 to 1-5 preserves prompt when all 3 on-screen tiles are <= 5', () async {
    final controller = createController(
      numberRange: NumberRange.oneToTen,
      seed: 77,
    );
    addTearDown(controller.dispose);
    voice.completeCurrent();
    await _flushMicrotasks();

    var safety = 0;
    while (controller.choices.any((t) => int.parse(t.key) > 5) &&
        safety < 100) {
      await solveCurrentPrompt(controller);
      safety++;
    }
    expect(controller.choices.every((t) => int.parse(t.key) <= 5), isTrue);

    final preservedTarget = controller.targetKey;
    final preservedKeys = controller.choices.map((c) => c.key).toList();
    voice.spoken.clear();

    controller.setNumberRange(NumberRange.oneToFive);
    expect(controller.targetKey, equals(preservedTarget));
    expect(controller.choices.map((c) => c.key).toList(), equals(preservedKeys));
    expect(voice.spoken, isEmpty);
  });

  test('350ms bounce debounce and progressive misses escalate spotlight 0 -> 1 -> 2 with NumberFindPromptCue repeat', () async {
    final controller = createController(seed: 14);
    addTearDown(controller.dispose);
    final effects = <FindActivityEffect>[];
    final sub = controller.effects.listen(effects.add);
    addTearDown(sub.cancel);

    final distractor =
        controller.choices.firstWhere((tile) => !tile.isTarget).key;
    final targetNum = int.parse(controller.targetKey);
    audio.played.clear();
    voice.spoken.clear();

    // Miss 1: plunk + wobble + calm repeat, spotlight 0.
    expect(controller.tapTile(distractor), isFalse);
    await _flushMicrotasks();
    expect(controller.missCount, equals(1));
    expect(controller.spotlightLevel, equals(0));
    expect(audio.played.last.cue, equals(SoundCue.activityWrongPlunk));
    expect(voice.spoken.last, equals(NumberFindPromptCue(targetNum)));
    expect(effects.last, isA<TileMissWobbleEffect>());

    // Debounced micro-tap at 349ms is ignored.
    clock.advance(const Duration(milliseconds: 349));
    expect(controller.tapTile(distractor), isFalse);
    expect(controller.missCount, equals(1));

    // Miss 2 at +1ms (350ms): spotlight escalates to 1 (target glows).
    clock.advance(const Duration(milliseconds: 1));
    expect(controller.tapTile(distractor), isFalse);
    await _flushMicrotasks();
    expect(controller.missCount, equals(2));
    expect(controller.spotlightLevel, equals(1));

    // Miss 3: spotlight escalates to 2 (wrong tiles dim).
    clock.advance(const Duration(milliseconds: 400));
    expect(controller.tapTile(distractor), isFalse);
    await _flushMicrotasks();
    expect(controller.missCount, equals(3));
    expect(controller.spotlightLevel, equals(2));
  });

  test('success speaks CountNumberCue, locks input, omits letter anchor, and advances 900ms post-voice only when completed', () async {
    final controller = createController(seed: 15);
    addTearDown(controller.dispose);
    final effects = <FindActivityEffect>[];
    final sub = controller.effects.listen(effects.add);
    addTearDown(sub.cancel);

    final firstTarget = controller.targetKey;
    final firstNumber = int.parse(firstTarget);
    audio.played.clear();
    voice.spoken.clear();

    expect(controller.tapTile(firstTarget), isTrue);
    await _flushMicrotasks();

    expect(controller.phase, equals(FindActivityPhase.celebrating));
    expect(controller.isInputLocked, isTrue);
    expect(controller.revealedAnchor, isNull);
    expect(audio.played.map((e) => e.cue), contains(SoundCue.activityCorrectChime));
    expect(voice.spoken.last, equals(CountNumberCue(firstNumber)));
    expect(effects.whereType<TargetSuccessEffect>().single.anchor, isNull);

    // Input locked while celebrating.
    clock.advance(const Duration(milliseconds: 500));
    expect(controller.tapTile(firstTarget), isFalse);

    // Does not advance while reinforcement voice is still playing.
    controller.tick(2.0);
    expect(controller.phase, equals(FindActivityPhase.celebrating));

    // Completing voice triggers 900ms post-voice countdown.
    voice.completeCurrent(VoicePlayResult.completed);
    await _flushMicrotasks();

    controller.tick(0.85);
    expect(controller.phase, equals(FindActivityPhase.celebrating));

    controller.tick(0.06);
    expect(controller.phase, equals(FindActivityPhase.prompting));
    expect(controller.targetKey, isNot(equals(firstTarget)));
  });

  test('interrupted reinforcement voice does NOT trigger 900ms auto-advance', () async {
    final controller = createController(seed: 16);
    addTearDown(controller.dispose);

    expect(controller.tapTile(controller.targetKey), isTrue);
    await _flushMicrotasks();

    voice.completeCurrent(VoicePlayResult.interrupted);
    await _flushMicrotasks();

    controller.tick(2.0);
    expect(controller.phase, equals(FindActivityPhase.celebrating));
  });

  test('every 5th prompt triggers mini-round finale chime and star shower before rolling over seamlessly', () async {
    final controller = createController(seed: 17);
    addTearDown(controller.dispose);
    final effects = <FindActivityEffect>[];
    final sub = controller.effects.listen(effects.add);
    addTearDown(sub.cancel);

    voice.completeCurrent();
    await _flushMicrotasks();

    for (var i = 1; i <= 4; i++) {
      expect(controller.promptNumberInRound, equals(i));
      await solveCurrentPrompt(controller);
    }
    expect(
      audio.played.where((e) => e.cue == SoundCue.activityRoundFinaleChime),
      isEmpty,
    );

    // 5th prompt triggers finale.
    expect(controller.promptNumberInRound, equals(5));
    clock.advance(const Duration(milliseconds: 400));
    expect(controller.tapTile(controller.targetKey), isTrue);
    await _flushMicrotasks();

    expect(
      audio.played.where((e) => e.cue == SoundCue.activityRoundFinaleChime),
      hasLength(1),
    );
    expect(effects.whereType<TargetSuccessEffect>().last.isFinale, isTrue);

    voice.completeCurrent();
    await _flushMicrotasks();
    controller.tick(0.95);
    expect(controller.promptNumberInRound, equals(1));
    expect(controller.phase, equals(FindActivityPhase.prompting));
  });

  test('gentle idle nudges repeat prompt in normal mode and pulse visual-only in Quiet Mode', () async {
    final controller = createController(seed: 18);
    addTearDown(controller.dispose);
    final effects = <FindActivityEffect>[];
    final sub = controller.effects.listen(effects.add);
    addTearDown(sub.cancel);

    voice.completeCurrent();
    await _flushMicrotasks();
    voice.spoken.clear();

    // Normal mode: 7s -> spoken repeat, +7s -> visual pulse, then quiet.
    controller.tick(7.0);
    expect(
      voice.spoken,
      equals([NumberFindPromptCue(int.parse(controller.targetKey))]),
    );
    voice.completeCurrent();
    await _flushMicrotasks();

    controller.tick(7.0);
    await _flushMicrotasks();
    expect(effects.whereType<TargetIdlePulseEffect>(), hasLength(1));

    voice.spoken.clear();
    controller.tick(15.0);
    await _flushMicrotasks();
    expect(voice.spoken, isEmpty);
    expect(effects.whereType<TargetIdlePulseEffect>(), hasLength(1));

    // Quiet Mode on a fresh controller: visual-only pulse at 7s, zero spoken repeat.
    settings.setQuietMode(true);
    final quietController = createController(seed: 20);
    addTearDown(quietController.dispose);
    final quietEffects = <FindActivityEffect>[];
    final quietSub = quietController.effects.listen(quietEffects.add);
    addTearDown(quietSub.cancel);

    voice.completeCurrent();
    await _flushMicrotasks();
    voice.spoken.clear();

    quietController.tick(7.0);
    await _flushMicrotasks();
    expect(voice.spoken, isEmpty);
    expect(quietEffects.whereType<TargetIdlePulseEffect>(), hasLength(1));
  });

  test('Wind-Down finishes active Number Find prompt before sleeping, and Wake Up starts fresh prompt', () async {
    final controller = createController(seed: 22);
    addTearDown(controller.dispose);
    voice.completeCurrent();
    await _flushMicrotasks();

    settings.startWindDown(const Duration(seconds: 5));
    clock.advance(const Duration(seconds: 6));
    settings.tick();

    expect(controller.isSleeping, isFalse);
    expect(controller.isPendingWindDownSleep, isTrue);

    // Solving active prompt enters sleep after celebration instead of advancing.
    clock.advance(const Duration(milliseconds: 400));
    expect(controller.tapTile(controller.targetKey), isTrue);
    voice.completeCurrent();
    await _flushMicrotasks();
    controller.tick(0.95);

    expect(controller.isSleeping, isTrue);

    // Sleepy taps alternate yawn/chime with zero speech.
    audio.played.clear();
    voice.spoken.clear();
    controller.handleSleepyTap();
    controller.handleSleepyTap();
    expect(
      audio.played.map((e) => e.cue),
      equals([SoundCue.windDownYawn, SoundCue.windDownChime]),
    );
    expect(voice.spoken, isEmpty);

    // Wake Up plays entry chime and speaks a fresh NumberFindPromptCue.
    audio.played.clear();
    settings.wakeUp();
    expect(controller.isSleeping, isFalse);
    expect(audio.played.map((e) => e.cue), equals([SoundCue.activityEntryChime]));
    expect(
      voice.spoken,
      equals([NumberFindPromptCue(int.parse(controller.targetKey))]),
    );
  });
}
