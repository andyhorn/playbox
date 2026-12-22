import 'dart:async';

import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:playbox/activities/activity_definition.dart';
import 'package:playbox/config/dev_flags.dart';
import 'package:playbox/controllers/activity_settings_controller.dart';
import 'package:playbox/controllers/parent_settings_controller.dart';
import 'package:playbox/flame/count_play_game.dart';
import 'package:playbox/flame/find_activity_game.dart';
import 'package:playbox/flame/playbox_activity_game.dart';
import 'package:playbox/ports/audio_port.dart';
import 'package:playbox/ports/clock.dart';
import 'package:playbox/ports/settings_store.dart';
import 'package:playbox/ports/voice_port.dart';
import 'package:playbox/ui/activity_stage_view.dart';
import 'package:playbox/ui/parent_corner_overlay.dart';
import 'package:playbox/ui/playbox_app.dart';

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

  void completeCurrent() {
    final current = _inFlight;
    _inFlight = null;
    current?.complete(VoicePlayResult.completed);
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

class _ActivityParentCornerHarness extends StatefulWidget {
  const _ActivityParentCornerHarness({
    required this.activity,
    required this.clock,
    required this.parentSettings,
    required this.activitySettings,
    required this.audio,
    required this.voice,
  });

  final ActivityDefinition activity;
  final Clock clock;
  final ParentSettingsController parentSettings;
  final ActivitySettingsController activitySettings;
  final AudioPort audio;
  final VoicePort voice;

  @override
  State<_ActivityParentCornerHarness> createState() =>
      _ActivityParentCornerHarnessState();
}

class _ActivityParentCornerHarnessState
    extends State<_ActivityParentCornerHarness> {
  bool _parentCornerOpen = false;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      home: Stack(
        children: [
          Positioned.fill(
            child: ActivityStageView(
              activity: widget.activity,
              clock: widget.clock,
              parentSettings: widget.parentSettings,
              activitySettings: widget.activitySettings,
              isPaused: _parentCornerOpen,
              audio: widget.audio,
              voice: widget.voice,
              onReturnHome: () {},
            ),
          ),
          Positioned(
            top: 16,
            right: 16,
            child: TextButton(
              onPressed: () => setState(() => _parentCornerOpen = true),
              child: const Text('Open Parent Corner'),
            ),
          ),
          if (_parentCornerOpen)
            Positioned.fill(
              child: ParentCornerOverlay(
                settings: widget.parentSettings,
                activitySettings: widget.activitySettings,
                devFlags: DevFlags.allEnabled,
                onClose: () => setState(() => _parentCornerOpen = false),
              ),
            ),
        ],
      ),
    );
  }
}

void main() {
  testWidgets(
    'Letter Find pauses timers & speech while Parent Corner is open and live-applies Letter Case and Letter Prompt Mode on close',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1366, 1200));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final store = InMemorySettingsStore();
      final clock = _FakeClock(DateTime(2026, 12, 11, 14, 0));
      final parentSettings = ParentSettingsController(
        settings: store,
        clock: clock,
      );
      final activitySettings = ActivitySettingsController(settings: store);
      addTearDown(parentSettings.dispose);
      addTearDown(activitySettings.dispose);

      final audio = _RecordingAudioPort();
      final voice = _ManualVoicePort();

      await tester.pumpWidget(
        _ActivityParentCornerHarness(
          activity: ActivityRegistry.byId(ActivityId.letterFind),
          clock: clock,
          parentSettings: parentSettings,
          activitySettings: activitySettings,
          audio: audio,
          voice: voice,
        ),
      );
      await tester.pump();

      final game = tester
          .widget<GameWidget<PlayboxActivityGame>>(
            find.byType(GameWidget<PlayboxActivityGame>),
          )
          .game! as FindActivityGame;
      final controller = game.controller;
      final initialTarget = controller.targetKey;
      final initialChoiceKeys = [for (final c in controller.choices) c.key];

      expect(voice.spoken, equals([LetterNamePromptCue(initialTarget)]));

      // Open Parent Corner -> pauses controller & stops in-flight speech.
      final stopsBefore = voice.stopCount;
      await tester.tap(find.text('Open Parent Corner'));
      await tester.pump();

      expect(controller.isPaused, isTrue);
      expect(voice.stopCount, greaterThan(stopsBefore));

      // Idle timers do NOT fire while Parent Corner is open.
      voice.spoken.clear();
      game.update(10.0);
      await tester.pump();
      expect(voice.spoken, isEmpty);

      // Change Letter Case -> Aa and Letter Prompt Mode -> Phonics Sounds.
      await tester.tap(find.text('Aa'));
      await tester.pump();
      await tester.tap(find.text('Phonics Sounds'));
      await tester.pump();

      // Close Parent Corner -> resumes & applies changes live.
      await tester.tap(find.byTooltip('Close Parent Corner'));
      await tester.pump();

      expect(controller.isPaused, isFalse);
      expect(controller.targetKey, equals(initialTarget));
      expect(
        [for (final c in controller.choices) c.key],
        equals(initialChoiceKeys),
      );
      expect(
        [for (final c in controller.choices) c.displayLabel],
        equals([
          for (final key in initialChoiceKeys)
            '${key.toUpperCase()}${key.toLowerCase()}',
        ]),
      );
      expect(
        [for (final tile in game.choiceTiles) tile.displayLabel],
        equals([
          for (final key in initialChoiceKeys)
            '${key.toUpperCase()}${key.toLowerCase()}',
        ]),
      );

      // Letter Prompt Mode did not auto-re-speak, but Speaker replay uses Phonics immediately.
      expect(voice.spoken, isEmpty);
      await tester.tap(find.bySemanticsLabel('Replay prompt'));
      await tester.pump();
      expect(voice.spoken, equals([LetterPhonicsPromptCue(initialTarget)]));
    },
  );

  testWidgets(
    'Number Find smart Number Range: expands without reset, narrows without reset if 1-5, and swaps immediately + speaks if 6-10 is on screen',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1366, 1200));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final store = InMemorySettingsStore();
      final clock = _FakeClock(DateTime(2026, 12, 11, 14, 15));
      final parentSettings = ParentSettingsController(
        settings: store,
        clock: clock,
      );
      final activitySettings = ActivitySettingsController(settings: store);
      addTearDown(parentSettings.dispose);
      addTearDown(activitySettings.dispose);

      final audio = _RecordingAudioPort();
      final voice = _ManualVoicePort();

      await tester.pumpWidget(
        _ActivityParentCornerHarness(
          activity: ActivityRegistry.byId(ActivityId.numberFind),
          clock: clock,
          parentSettings: parentSettings,
          activitySettings: activitySettings,
          audio: audio,
          voice: voice,
        ),
      );
      await tester.pump();

      final game = tester
          .widget<GameWidget<PlayboxActivityGame>>(
            find.byType(GameWidget<PlayboxActivityGame>),
          )
          .game! as FindActivityGame;
      final controller = game.controller;
      final initialTarget = controller.targetKey;
      voice.completeCurrent();
      await tester.pump();

      // 1. Expand 1-5 -> 1-10: keeps current prompt.
      await tester.tap(find.text('Open Parent Corner'));
      await tester.pump();
      await tester.tap(find.text('1–10'));
      await tester.pump();
      await tester.tap(find.byTooltip('Close Parent Corner'));
      await tester.pump();

      expect(controller.numberRange, equals(NumberRange.oneToTen));
      expect(controller.targetKey, equals(initialTarget));

      // 2. Narrow back 1-10 -> 1-5 while all 3 on-screen tiles are still <= 5: keeps prompt!
      voice.spoken.clear();
      await tester.tap(find.text('Open Parent Corner'));
      await tester.pump();
      await tester.tap(find.text('1–5'));
      await tester.pump();
      await tester.tap(find.byTooltip('Close Parent Corner'));
      await tester.pump();

      expect(controller.numberRange, equals(NumberRange.oneToFive));
      expect(controller.targetKey, equals(initialTarget));
      expect(voice.spoken, isEmpty);

      // 3. Expand to 1-10 and advance prompts until at least one on-screen tile is > 5.
      await tester.tap(find.text('Open Parent Corner'));
      await tester.pump();
      await tester.tap(find.text('1–10'));
      await tester.pump();
      await tester.tap(find.byTooltip('Close Parent Corner'));
      await tester.pump();

      var attempts = 0;
      while (!controller.choices.any((c) => int.parse(c.key) > 5) &&
          attempts < 20) {
        clock.advance(const Duration(milliseconds: 500));
        controller.tapTile(controller.targetKey);
        voice.completeCurrent();
        await tester.pump();
        game.update(1.0);
        await tester.pump();
        voice.completeCurrent();
        await tester.pump();
        attempts++;
      }
      expect(
        controller.choices.any((c) => int.parse(c.key) > 5),
        isTrue,
        reason: 'Expected an active prompt with a 6-10 tile',
      );

      // 4. Narrow 1-10 -> 1-5 while a 6-10 tile is on screen -> swaps to fresh 1-5 prompt on close & speaks it!
      voice.spoken.clear();
      await tester.tap(find.text('Open Parent Corner'));
      await tester.pump();
      await tester.tap(find.text('1–5'));
      await tester.pump();
      // Still paused: must not speak while Parent Corner is open.
      expect(voice.spoken, isEmpty);

      await tester.tap(find.byTooltip('Close Parent Corner'));
      await tester.pump();

      expect(controller.numberRange, equals(NumberRange.oneToFive));
      expect(
        controller.choices.every((c) => int.parse(c.key) <= 5),
        isTrue,
      );
      final swappedTarget = int.parse(controller.targetKey);
      expect(swappedTarget, inInclusiveRange(1, 5));
      expect(voice.spoken, equals([NumberFindPromptCue(swappedTarget)]));
    },
  );

  testWidgets(
    'Count Play pauses while Parent Corner is open and live-applies Number Range smartly on close',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1366, 1200));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final store = InMemorySettingsStore();
      final clock = _FakeClock(DateTime(2026, 12, 11, 14, 30));
      final parentSettings = ParentSettingsController(
        settings: store,
        clock: clock,
      );
      final activitySettings = ActivitySettingsController(settings: store);
      addTearDown(parentSettings.dispose);
      addTearDown(activitySettings.dispose);

      final audio = _RecordingAudioPort();
      final voice = _ManualVoicePort();

      await tester.pumpWidget(
        _ActivityParentCornerHarness(
          activity: ActivityRegistry.byId(ActivityId.countPlay),
          clock: clock,
          parentSettings: parentSettings,
          activitySettings: activitySettings,
          audio: audio,
          voice: voice,
        ),
      );
      await tester.pump();

      final game = tester
          .widget<GameWidget<PlayboxActivityGame>>(
            find.byType(GameWidget<PlayboxActivityGame>),
          )
          .game! as CountPlayGame;
      final controller = game.controller;
      final initialTarget = controller.targetCount;
      final initialGen = controller.promptGeneration;

      // Open Parent Corner -> pauses controller & stops speech; idle nudges stay frozen.
      final stopsBefore = voice.stopCount;
      await tester.tap(find.text('Open Parent Corner'));
      await tester.pump();
      expect(controller.isPaused, isTrue);
      expect(voice.stopCount, greaterThan(stopsBefore));

      voice.spoken.clear();
      clock.advance(const Duration(seconds: 20));
      game.update(0.1);
      await tester.pump();
      expect(voice.spoken, isEmpty);

      // Expand 1-5 -> 1-10: preserves current Prompt on close.
      await tester.tap(find.text('1–10'));
      await tester.pump();
      await tester.tap(find.byTooltip('Close Parent Corner'));
      await tester.pump();

      expect(controller.isPaused, isFalse);
      expect(controller.numberRange, equals(NumberRange.oneToTen));
      expect(controller.targetCount, equals(initialTarget));
      expect(controller.promptGeneration, equals(initialGen));

      // Advance prompts until targetCount > 5.
      var attempts = 0;
      while (controller.targetCount <= 5 && attempts < 15) {
        for (var i = 0; i < controller.targetCount; i++) {
          controller.dropPropInZone(i);
        }
        voice.completeCurrent();
        await tester.pump();
        voice.completeCurrent();
        await tester.pump();
        clock.advance(const Duration(seconds: 1));
        game.update(0.1);
        await tester.pump();
        voice.completeCurrent();
        await tester.pump();
        attempts++;
      }
      expect(controller.targetCount, greaterThan(5));
      final genBeforeNarrow = controller.promptGeneration;

      // Narrow 1-10 -> 1-5 while targetCount > 5 -> swaps on close & speaks fresh 1-5 prompt!
      voice.spoken.clear();
      await tester.tap(find.text('Open Parent Corner'));
      await tester.pump();
      await tester.tap(find.text('1–5'));
      await tester.pump();
      expect(voice.spoken, isEmpty);

      await tester.tap(find.byTooltip('Close Parent Corner'));
      await tester.pump();

      expect(controller.numberRange, equals(NumberRange.oneToFive));
      expect(controller.promptGeneration, greaterThan(genBeforeNarrow));
      expect(controller.targetCount, inInclusiveRange(1, 5));
      expect(
        voice.spoken,
        equals([CountPlayPromptCue(controller.targetCount)]),
      );
    },
  );

  testWidgets(
    'PlayboxApp wires ActivitySettingsController into ParentCornerOverlay and keeps Wind-Down ticking while open',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1366, 1200));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final store = InMemorySettingsStore();
      final clock = _FakeClock(DateTime(2026, 12, 11, 19, 0));
      final audio = _RecordingAudioPort();
      final voice = _ManualVoicePort();

      await tester.pumpWidget(
        PlayboxApp(
          audio: audio,
          clock: clock,
          settings: store,
          voice: voice,
          devFlags: DevFlags.allEnabled,
        ),
      );
      await tester.pump();

      // Hold Parent Gate for 3s to open Parent Corner.
      final gateFinder = find.bySemanticsLabel('Parent Gate');
      final gesture = await tester.startGesture(tester.getCenter(gateFinder));
      await tester.pump();
      clock.advance(const Duration(seconds: 3));
      await tester.pump(const Duration(milliseconds: 16));
      await gesture.up();
      await tester.pump();

      expect(find.text('Parent Corner'), findsOneWidget);
      expect(find.text('Activities'), findsOneWidget);

      // Update Activity settings and schedule Wind-Down while Parent Corner is open.
      await tester.tap(find.text('abc'));
      await tester.pump();
      await tester.tap(find.text('Phonics Sounds'));
      await tester.pump();
      await tester.tap(find.text('1–10'));
      await tester.pump();
      await tester.tap(find.text('10 min'));
      await tester.pump();

      expect(store.getString(ActivitySettingsKeys.letterCase), equals('lowercase'));
      expect(
        store.getString(ActivitySettingsKeys.letterPromptMode),
        equals('phonicsSound'),
      );
      expect(
        store.getString(ActivitySettingsKeys.numberRange),
        equals('oneToTen'),
      );

      // ParentSettingsController.tick() continues running while Parent Corner is open.
      clock.advance(const Duration(minutes: 10));
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('Wind-Down is active'), findsOneWidget);
    },
  );

  testWidgets(
    'Letter Find waking up from Wind-Down in Parent Corner speaks fresh prompt upon closing Parent Corner',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1366, 1200));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final store = InMemorySettingsStore();
      final clock = _FakeClock(DateTime(2026, 12, 11, 20, 0));
      final parentSettings = ParentSettingsController(
        settings: store,
        clock: clock,
      );
      final activitySettings = ActivitySettingsController(settings: store);
      addTearDown(parentSettings.dispose);
      addTearDown(activitySettings.dispose);

      parentSettings.triggerWindDownNow();

      final audio = _RecordingAudioPort();
      final voice = _ManualVoicePort();

      await tester.pumpWidget(
        _ActivityParentCornerHarness(
          activity: ActivityRegistry.byId(ActivityId.letterFind),
          clock: clock,
          parentSettings: parentSettings,
          activitySettings: activitySettings,
          audio: audio,
          voice: voice,
        ),
      );
      await tester.pump();

      final game = tester
          .widget<GameWidget<PlayboxActivityGame>>(
            find.byType(GameWidget<PlayboxActivityGame>),
          )
          .game! as FindActivityGame;
      final controller = game.controller;
      expect(controller.isSleeping, isTrue);

      await tester.tap(find.text('Open Parent Corner'));
      await tester.pump();
      voice.spoken.clear();

      await tester.tap(find.text('Wake Up'));
      await tester.pump();
      expect(controller.isSleeping, isFalse);
      expect(voice.spoken, isEmpty);

      await tester.tap(find.byTooltip('Close Parent Corner'));
      await tester.pump();
      expect(
        voice.spoken,
        equals([LetterNamePromptCue(controller.targetKey)]),
      );
    },
  );
}
