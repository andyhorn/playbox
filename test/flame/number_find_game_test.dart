import 'dart:async';
import 'dart:math' as math;

import 'package:flame/components.dart';
import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:playbox/activities/activity_definition.dart';
import 'package:playbox/activities/activity_typography.dart';
import 'package:playbox/controllers/find_activity_controller.dart';
import 'package:playbox/controllers/parent_settings_controller.dart';
import 'package:playbox/flame/find_activity_game.dart';
import 'package:playbox/flame/padded_hitbox.dart';
import 'package:playbox/flame/playbox_activity_game.dart';
import 'package:playbox/flame/wind_down_fade.dart';
import 'package:playbox/ports/audio_port.dart';
import 'package:playbox/ports/clock.dart';
import 'package:playbox/ports/settings_store.dart';
import 'package:playbox/ports/voice_port.dart';
import 'package:playbox/ui/activity_stage_view.dart';
import 'package:playbox/ui/speaker_button.dart';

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

void main() {
  testWidgets('Number Find renders 3 centered 260px Choice Tiles with 64px gutter, 30px PaddedHitbox, and 1-5 default range', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1366, 1024));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final clock = _FakeClock(DateTime(2026, 12, 11, 10, 0));
    final settings = ParentSettingsController(
      settings: InMemorySettingsStore(),
      clock: clock,
    );
    addTearDown(settings.dispose);

    final audio = _RecordingAudioPort();
    final voice = _ManualVoicePort();
    final controller = FindActivityController(
      mode: FindActivityMode.numbers,
      audio: audio,
      voice: voice,
      clock: clock,
      parentSettings: settings,
      random: math.Random(11),
    );
    addTearDown(controller.dispose);

    final game = FindActivityGame(
      activity: ActivityRegistry.byId(ActivityId.numberFind),
      parentSettings: settings,
      audio: audio,
      controller: controller,
      random: math.Random(11),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: GameWidget<FindActivityGame>(game: game),
      ),
    );
    await tester.pump();
    game.update(0.016);

    expect(game.choiceTiles, hasLength(3));
    for (final tile in game.choiceTiles) {
      expect(tile.size, equals(Vector2.all(260)));
      expect(tile.isNumberMode, isTrue);
      expect(int.parse(tile.tileKey), inInclusiveRange(1, 5));
    }

    final left = game.choiceTiles[0];
    final center = game.choiceTiles[1];
    final right = game.choiceTiles[2];
    expect(center.position.x, closeTo(683.0, 0.01));
    expect(center.position.x - left.position.x, closeTo(260.0 + 64.0, 0.01));
    expect(right.position.x - center.position.x, closeTo(260.0 + 64.0, 0.01));

    // PaddedHitbox accepts a tap 24px outside the target tile's visual edge (within 30px padding).
    final targetTile = game.choiceTiles.firstWhere((t) => t.isTarget);
    final paddedEdgeTap = Offset(
      targetTile.position.x - 130 - (PaddedHitbox.hitboxPadding - 6),
      targetTile.position.y,
    );
    game.handleTapAtVirtualPosition(paddedEdgeTap);
    await tester.pump();
    game.update(0.016);

    expect(controller.phase, equals(FindActivityPhase.celebrating));
    // Number Find does not show a Letter Find anchor reveal card.
    expect(game.anchorReveal, isNull);
    expect(
      game.world.children.whereType<ParticleSystemComponent>(),
      isNotEmpty,
    );
  });

  testWidgets('Number Find renders open-top 4 with Andika Bold cv04=1 at 144pt and two-digit 10 at 124pt', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1366, 1024));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final clock = _FakeClock(DateTime(2026, 12, 11, 10, 0));
    final settings = ParentSettingsController(
      settings: InMemorySettingsStore(),
      clock: clock,
    );
    addTearDown(settings.dispose);

    final audio = _RecordingAudioPort();
    final voice = _ManualVoicePort();
    final controller = FindActivityController(
      mode: FindActivityMode.numbers,
      initialNumberRange: NumberRange.oneToTen,
      audio: audio,
      voice: voice,
      clock: clock,
      parentSettings: settings,
      random: math.Random(4),
    );
    addTearDown(controller.dispose);

    final game = FindActivityGame(
      activity: ActivityRegistry.byId(ActivityId.numberFind),
      parentSettings: settings,
      audio: audio,
      controller: controller,
      random: math.Random(4),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: GameWidget<FindActivityGame>(game: game),
      ),
    );
    await tester.pump();
    game.update(0.016);

    var verifiedFour = false;
    var verifiedTen = false;

    for (var i = 0; i < 15 && (!verifiedFour || !verifiedTen); i++) {
      for (final tile in game.choiceTiles) {
        final style = tile.glyphTextStyle();
        expect(style.fontFamily, equals(ActivityTypography.fontFamily));
        expect(style.fontWeight, equals(FontWeight.w700));
        expect(
          style.fontFeatures,
          contains(const FontFeature('cv04', 1)),
        );
        if (tile.displayLabel == '4') {
          expect(style.fontSize, equals(144.0));
          verifiedFour = true;
        } else if (tile.displayLabel == '10') {
          expect(style.fontSize, equals(124.0));
          verifiedTen = true;
        } else {
          expect(style.fontSize, equals(144.0));
        }
      }

      // Solve current prompt to advance through the 1-10 shuffle bag.
      final targetTile = game.choiceTiles.firstWhere((t) => t.isTarget);
      clock.advance(const Duration(milliseconds: 400));
      game.handleTapAtVirtualPosition(
        Offset(targetTile.position.x, targetTile.position.y),
      );
      await tester.pump();
      voice.completeCurrent();
      await tester.pump();
      game.update(0.95);
      await tester.pump();
    }

    expect(verifiedFour, isTrue);
    expect(verifiedTen, isTrue);
  });

  testWidgets('Number Find renders progressive miss glow/dimming, celebrates, and advances post-voice', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1366, 1024));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final clock = _FakeClock(DateTime(2026, 12, 11, 10, 0));
    final settings = ParentSettingsController(
      settings: InMemorySettingsStore(),
      clock: clock,
    );
    addTearDown(settings.dispose);

    final audio = _RecordingAudioPort();
    final voice = _ManualVoicePort();
    final controller = FindActivityController(
      mode: FindActivityMode.numbers,
      audio: audio,
      voice: voice,
      clock: clock,
      parentSettings: settings,
      random: math.Random(21),
    );
    addTearDown(controller.dispose);

    final game = FindActivityGame(
      activity: ActivityRegistry.byId(ActivityId.numberFind),
      parentSettings: settings,
      audio: audio,
      controller: controller,
      random: math.Random(21),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: GameWidget<FindActivityGame>(game: game),
      ),
    );
    await tester.pump();
    game.update(0.016);

    final targetTile = game.choiceTiles.firstWhere((t) => t.isTarget);
    final distractorTile = game.choiceTiles.firstWhere((t) => !t.isTarget);
    final distractorPos = Offset(
      distractorTile.position.x,
      distractorTile.position.y,
    );

    // Miss 1: no glow or dim yet.
    game.handleTapAtVirtualPosition(distractorPos);
    await tester.pump();
    expect(targetTile.isGlowing, isFalse);
    expect(distractorTile.isDimmed, isFalse);

    // Miss 2: target glows gently.
    clock.advance(const Duration(milliseconds: 400));
    game.handleTapAtVirtualPosition(distractorPos);
    await tester.pump();
    expect(targetTile.isGlowing, isTrue);
    expect(distractorTile.isDimmed, isFalse);

    // Miss 3: wrong tiles dim so target is unmistakable.
    clock.advance(const Duration(milliseconds: 400));
    game.handleTapAtVirtualPosition(distractorPos);
    await tester.pump();
    expect(targetTile.isGlowing, isTrue);
    expect(distractorTile.isDimmed, isTrue);

    // Tap target -> speaks CountNumberCue, celebrates, then advances 900ms post-voice.
    final previousTarget = controller.targetKey;
    clock.advance(const Duration(milliseconds: 400));
    game.handleTapAtVirtualPosition(
      Offset(targetTile.position.x, targetTile.position.y),
    );
    await tester.pump();
    expect(controller.phase, equals(FindActivityPhase.celebrating));
    expect(
      voice.spoken.last,
      equals(CountNumberCue(int.parse(previousTarget))),
    );
    expect(game.anchorReveal, isNull);

    voice.completeCurrent();
    await tester.pump();
    game.update(0.95);
    await tester.pump();

    expect(controller.phase, equals(FindActivityPhase.prompting));
    expect(controller.targetKey, isNot(equals(previousTarget)));
  });

  testWidgets('ActivityStageView mounts FindActivityGame for Number Find, replays via SpeakerButton, and sleeps/wakes cleanly', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1366, 1024));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final clock = _FakeClock(DateTime(2026, 12, 11, 20, 0));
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
    final initialTarget = int.parse(findGame.controller.targetKey);
    expect(initialTarget, inInclusiveRange(1, 5));

    // SpeakerButton replays active Number Find prompt.
    voice.completeCurrent();
    await tester.pump();
    voice.spoken.clear();

    await tester.tap(find.bySemanticsLabel('Replay prompt'));
    await tester.pump();
    expect(voice.spoken, equals([NumberFindPromptCue(initialTarget)]));
    expect(
      tester.widget<SpeakerButton>(find.byType(SpeakerButton)).isSpeaking,
      isTrue,
    );

    // Immediate Wind-Down dims stage and disables SpeakerButton.
    settings.triggerWindDownNow();
    await tester.pump();
    expect(findGame.isSleeping, isTrue);
    expect(
      tester.widget<SpeakerButton>(find.byType(SpeakerButton)).enabled,
      isFalse,
    );

    findGame.update(windDownFadeSeconds);
    expect(findGame.nightness, equals(1.0));

    // Wake Up re-enables SpeakerButton and starts a fresh Number Find prompt.
    settings.wakeUp();
    await tester.pump();
    expect(findGame.isSleeping, isFalse);
    expect(
      tester.widget<SpeakerButton>(find.byType(SpeakerButton)).enabled,
      isTrue,
    );
  });
}
