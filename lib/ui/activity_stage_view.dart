import 'dart:async';

import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:playbox/activities/activity_definition.dart';
import 'package:playbox/controllers/find_activity_controller.dart';
import 'package:playbox/controllers/parent_settings_controller.dart';
import 'package:playbox/flame/find_activity_game.dart';
import 'package:playbox/flame/playbox_activity_game.dart';
import 'package:playbox/ports/audio_port.dart';
import 'package:playbox/ports/clock.dart';
import 'package:playbox/ports/voice_port.dart';
import 'package:playbox/ui/home_button.dart';
import 'package:playbox/ui/speaker_button.dart';

/// Shared Flutter shell for Playbox v2 Letters & Numbers Activities.
///
/// Hosts a `1366×1024` [PlayboxActivityGame] canvas alongside the top-left
/// two-tap [HomeButton] and top-center pulsing [SpeakerButton].
class ActivityStageView extends StatefulWidget {
  /// Creates an Activity stage shell for [activity].
  const ActivityStageView({
    super.key,
    required this.activity,
    required this.clock,
    required this.parentSettings,
    required this.audio,
    required this.voice,
    required this.onReturnHome,
    this.game,
    this.onReplayPrompt,
    this.isSpeaking,
  });

  /// Active Activity definition supplying theme colors and entry metadata.
  final ActivityDefinition activity;

  /// Clock used by the Home button countdown and Activity timers.
  final Clock clock;

  /// App-wide parent settings controlling Quiet Mode and Wind-Down sleep.
  final ParentSettingsController parentSettings;

  /// Routed audio port for SFX and Wind-Down sleep cues.
  final AudioPort audio;

  /// Routed single-channel voice port for spoken Activity Prompts.
  final VoicePort voice;

  /// Called when the child confirms returning home via the two-tap Home button.
  final VoidCallback onReturnHome;

  /// Optional custom [PlayboxActivityGame] instance (defaults to the smoke-test shell).
  final PlayboxActivityGame? game;

  /// Optional custom handler for tapping the top-center [SpeakerButton].
  final VoidCallback? onReplayPrompt;

  /// Optional externally controlled speaking state for [SpeakerButton].
  final bool? isSpeaking;

  @override
  State<ActivityStageView> createState() => _ActivityStageViewState();
}

class _ActivityStageViewState extends State<ActivityStageView> {
  late PlayboxActivityGame _game;
  FindActivityController? _findController;
  bool _internalSpeaking = false;
  int _speakSerial = 0;

  @override
  void initState() {
    super.initState();
    _game = _createOrAttachGame();
    widget.parentSettings.addListener(_onParentSettingsChanged);
  }

  PlayboxActivityGame _createOrAttachGame() {
    _disposeOwnedController();
    if (widget.game != null) {
      return widget.game!;
    }
    return switch (widget.activity.id) {
      ActivityId.letterFind => _createLetterFindGame(),
      ActivityId.numberFind || ActivityId.countPlay => PlayboxActivityGame(
          activity: widget.activity,
          parentSettings: widget.parentSettings,
          audio: widget.audio,
        ),
    };
  }

  FindActivityGame _createLetterFindGame() {
    final controller = FindActivityController(
      mode: FindActivityMode.letters,
      audio: widget.audio,
      voice: widget.voice,
      clock: widget.clock,
      parentSettings: widget.parentSettings,
    );
    controller.addListener(_onControllerChanged);
    _findController = controller;
    return FindActivityGame(
      activity: widget.activity,
      parentSettings: widget.parentSettings,
      audio: widget.audio,
      controller: controller,
    );
  }

  void _disposeOwnedController() {
    final controller = _findController;
    if (controller == null) return;
    controller.removeListener(_onControllerChanged);
    controller.dispose();
    _findController = null;
  }

  void _onControllerChanged() {
    if (mounted) {
      setState(() {});
    }
  }

  @override
  void didUpdateWidget(covariant ActivityStageView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.parentSettings != widget.parentSettings) {
      oldWidget.parentSettings.removeListener(_onParentSettingsChanged);
      widget.parentSettings.addListener(_onParentSettingsChanged);
    }
    if (oldWidget.activity.id != widget.activity.id ||
        oldWidget.game != widget.game ||
        oldWidget.parentSettings != widget.parentSettings ||
        oldWidget.audio != widget.audio ||
        oldWidget.voice != widget.voice) {
      _game = _createOrAttachGame();
    }
  }

  void _onParentSettingsChanged() {
    if (_findController == null && widget.parentSettings.windDownActive) {
      _speakSerial++;
      if (_internalSpeaking) {
        _internalSpeaking = false;
      }
      unawaited(widget.voice.stop());
    }
    if (mounted) {
      setState(() {});
    }
  }

  VoiceCue _defaultSmokeCue() => switch (widget.activity.id) {
        ActivityId.letterFind => const LetterNamePromptCue('A'),
        ActivityId.numberFind => const NumberFindPromptCue(4),
        ActivityId.countPlay => const CountPlayPromptCue(4),
      };

  void _handleReplayPrompt() {
    if (_game.isSleeping) return;
    if (widget.onReplayPrompt != null) {
      widget.onReplayPrompt!();
      return;
    }
    if (_findController != null) {
      _findController!.replayPrompt();
      return;
    }
    final serial = ++_speakSerial;
    setState(() => _internalSpeaking = true);
    unawaited(
      widget.voice.speak(_defaultSmokeCue()).whenComplete(() {
        if (!mounted || serial != _speakSerial) return;
        setState(() => _internalSpeaking = false);
      }),
    );
  }

  void _handleReturnHome() {
    _speakSerial++;
    unawaited(widget.voice.stop());
    widget.onReturnHome();
  }

  @override
  void dispose() {
    widget.parentSettings.removeListener(_onParentSettingsChanged);
    _disposeOwnedController();
    unawaited(widget.voice.stop());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isSleeping = _game.isSleeping;
    final speaking = !isSleeping &&
        (widget.isSpeaking ?? _findController?.isSpeaking ?? _internalSpeaking);

    return Scaffold(
      body: Stack(
        children: [
          Positioned.fill(
            child: Listener(
              behavior: HitTestBehavior.opaque,
              onPointerDown: (event) =>
                  _game.handlePointerDown(event.localPosition),
              child: GameWidget<PlayboxActivityGame>(game: _game),
            ),
          ),
          Positioned(
            top: 16,
            left: 16,
            child: SafeArea(
              child: HomeButton(
                clock: widget.clock,
                onReturnHome: _handleReturnHome,
              ),
            ),
          ),
          Positioned(
            top: 4,
            left: 0,
            right: 0,
            child: SafeArea(
              child: Center(
                child: SpeakerButton(
                  isSpeaking: speaking,
                  enabled: !isSleeping,
                  onPressed: _handleReplayPrompt,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
