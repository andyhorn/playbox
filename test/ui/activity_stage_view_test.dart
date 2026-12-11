import 'dart:async';

import 'package:flame/components.dart';
import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:playbox/activities/activity_definition.dart';
import 'package:playbox/controllers/find_activity_controller.dart';
import 'package:playbox/controllers/parent_settings_controller.dart';
import 'package:playbox/flame/find_activity_game.dart';
import 'package:playbox/flame/playbox_activity_game.dart';
import 'package:playbox/flame/wind_down_fade.dart';
import 'package:playbox/ports/audio_port.dart';
import 'package:playbox/ports/clock.dart';
import 'package:playbox/ports/settings_store.dart';
import 'package:playbox/ports/voice_port.dart';
import 'package:playbox/ui/activity_stage_view.dart';
import 'package:playbox/ui/speaker_button.dart';

import '../helpers/home_button.dart';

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

void main() {
  testWidgets('ActivityStageView renders 1366x1024 Flame shell, replays voice on SpeakerButton tap, and exits via two-tap HomeButton', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1366, 1024));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final clock = _FakeClock(DateTime(2026, 12, 10, 15, 0));
    final settings = ParentSettingsController(
      settings: InMemorySettingsStore(),
      clock: clock,
    );
    addTearDown(settings.dispose);

    final audio = _RecordingAudioPort();
    final voice = _ManualVoicePort();
    var returnedHome = false;

    final activity = ActivityRegistry.byId(ActivityId.numberFind);
    final smokeGame = PlayboxActivityGame(
      activity: activity,
      parentSettings: settings,
      audio: audio,
    );

    await tester.pumpWidget(
      MaterialApp(
        home: ActivityStageView(
          activity: activity,
          clock: clock,
          parentSettings: settings,
          audio: audio,
          voice: voice,
          game: smokeGame,
          onReturnHome: () => returnedHome = true,
        ),
      ),
    );
    await tester.pump();

    final gameWidget = tester.widget<GameWidget<PlayboxActivityGame>>(
      find.byType(GameWidget<PlayboxActivityGame>),
    );
    final game = gameWidget.game!;
    expect(game.activity.id, equals(ActivityId.numberFind));
    expect(game.nightness, equals(0.0));
    expect(game.isSleeping, isFalse);

    // Tap top-center SpeakerButton -> starts speaking & pulses.
    final speakerFinder = find.bySemanticsLabel('Replay prompt');
    expect(speakerFinder, findsOneWidget);
    await tester.tap(speakerFinder);
    await tester.pump();

    expect(voice.spoken, equals([const NumberFindPromptCue(4)]));
    expect(
      tester.widget<SpeakerButton>(find.byType(SpeakerButton)).isSpeaking,
      isTrue,
    );

    // Complete voice playback -> stops pulsing.
    voice.completeCurrent();
    await tester.pump();
    expect(
      tester.widget<SpeakerButton>(find.byType(SpeakerButton)).isSpeaking,
      isFalse,
    );

    // Two-tap HomeButton stops voice and triggers onReturnHome.
    await tapHomeToReturn(tester);
    expect(returnedHome, isTrue);
    expect(voice.stopCount, greaterThanOrEqualTo(1));
  });

  testWidgets('ActivityStageView dims Nightness 0 -> 1 during Wind-Down, disables SpeakerButton, and reacts to sleepy taps', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1366, 1024));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final clock = _FakeClock(DateTime(2026, 12, 10, 20, 0));
    final settings = ParentSettingsController(
      settings: InMemorySettingsStore(),
      clock: clock,
    );
    addTearDown(settings.dispose);

    final audio = _RecordingAudioPort();
    final voice = _ManualVoicePort();

    await tester.pumpWidget(
      MaterialApp(
        home: ActivityStageView(
          activity: ActivityRegistry.byId(ActivityId.letterFind),
          clock: clock,
          parentSettings: settings,
          audio: audio,
          voice: voice,
          onReturnHome: () {},
        ),
      ),
    );
    await tester.pump();

    final game = tester
        .widget<GameWidget<PlayboxActivityGame>>(
          find.byType(GameWidget<PlayboxActivityGame>),
        )
        .game!;

    // Trigger Wind-Down sleep.
    settings.triggerWindDownNow();
    await tester.pump();

    expect(game.isSleeping, isTrue);
    expect(voice.stopCount, greaterThanOrEqualTo(1));
    expect(
      tester.widget<SpeakerButton>(find.byType(SpeakerButton)).enabled,
      isFalse,
    );

    // Advance Flame game through the full Wind-Down fade (0 -> 1).
    game.update(windDownFadeSeconds / 2);
    expect(game.nightness, greaterThan(0.0));
    expect(game.nightness, lessThan(1.0));
    game.update(windDownFadeSeconds);
    expect(game.nightness, equals(1.0));

    // Tapping sleeping stage alternates windDownYawn / windDownChime and spawns sleepy Zzz particles.
    game.handleTapAtVirtualPosition(const Offset(683, 512));
    game.update(0.016);
    expect(audio.played.last.cue, equals(SoundCue.windDownYawn));
    expect(
      game.world.children.whereType<ParticleSystemComponent>(),
      isNotEmpty,
    );

    game.handleTapAtVirtualPosition(const Offset(500, 512));
    expect(audio.played.last.cue, equals(SoundCue.windDownChime));
  });

  testWidgets('ActivityStageView wires ActivityId.numberFind to FindActivityGame in numbers mode', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1366, 1024));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final clock = _FakeClock(DateTime(2026, 12, 11, 15, 0));
    final settings = ParentSettingsController(
      settings: InMemorySettingsStore(),
      clock: clock,
    );
    addTearDown(settings.dispose);

    final audio = _RecordingAudioPort();
    final voice = _ManualVoicePort();

    await tester.pumpWidget(
      MaterialApp(
        home: ActivityStageView(
          activity: ActivityRegistry.byId(ActivityId.numberFind),
          clock: clock,
          parentSettings: settings,
          audio: audio,
          voice: voice,
          onReturnHome: () {},
        ),
      ),
    );
    await tester.pump();

    final game = tester
        .widget<GameWidget<PlayboxActivityGame>>(
          find.byType(GameWidget<PlayboxActivityGame>),
        )
        .game!;
    expect(game, isA<FindActivityGame>());
    final findGame = game as FindActivityGame;
    expect(findGame.controller.mode, equals(FindActivityMode.numbers));
    expect(findGame.controller.numberRange, equals(NumberRange.oneToFive));

    final targetNumber = int.parse(findGame.controller.targetKey);
    expect(targetNumber, inInclusiveRange(1, 5));
    expect(voice.spoken, equals([NumberFindPromptCue(targetNumber)]));

    voice.completeCurrent();
    await tester.pump();
    voice.spoken.clear();

    await tester.tap(find.bySemanticsLabel('Replay prompt'));
    await tester.pump();
    expect(voice.spoken, equals([NumberFindPromptCue(targetNumber)]));
  });
}
