import 'dart:async';

import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:playbox/activities/activity_definition.dart';
import 'package:playbox/controllers/activity_settings_controller.dart';
import 'package:playbox/controllers/count_play_controller.dart';
import 'package:playbox/controllers/find_activity_controller.dart';
import 'package:playbox/controllers/parent_settings_controller.dart';
import 'package:playbox/flame/count_play_game.dart';
import 'package:playbox/flame/find_activity_game.dart';
import 'package:playbox/flame/playbox_activity_game.dart';
import 'package:playbox/ports/audio_port.dart';
import 'package:playbox/ports/clock.dart';
import 'package:playbox/ports/voice_port.dart';
import 'package:playbox/ui/coloring_stage.dart';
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
    this.activitySettings,
    this.isPaused = false,
    this.playEntryChime = true,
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

  /// Optional Parent Corner Activity settings controller for live-apply controls.
  final ActivitySettingsController? activitySettings;

  /// Whether the active Activity is paused (for example while Parent Corner is open).
  final bool isPaused;

  /// Whether the owned Activity controller should play its entry or Wind-Down chime on mount.
  final bool playEntryChime;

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
  PlayboxActivityGame? _game;
  FindActivityController? _findController;
  CountPlayController? _countPlayController;
  bool _internalSpeaking = false;
  int _speakSerial = 0;

  @override
  void initState() {
    super.initState();
    _game = _createOrAttachGame();
    if (widget.isPaused) {
      _pauseActiveController();
    }
    widget.parentSettings.addListener(_onParentSettingsChanged);
    widget.activitySettings?.addListener(_onActivitySettingsChanged);
  }

  PlayboxActivityGame? _createOrAttachGame() {
    _disposeOwnedControllers();
    if (widget.game != null) {
      return widget.game!;
    }
    return switch (widget.activity.id) {
      ActivityId.coloring => null,
      ActivityId.letterFind => _createFindGame(FindActivityMode.letters),
      ActivityId.numberFind => _createFindGame(FindActivityMode.numbers),
      ActivityId.countPlay => _createCountPlayGame(),
    };
  }

  FindActivityGame _createFindGame(FindActivityMode mode) {
    final activitySettings = widget.activitySettings;
    final controller = FindActivityController(
      mode: mode,
      audio: widget.audio,
      voice: widget.voice,
      clock: widget.clock,
      parentSettings: widget.parentSettings,
      initialLetterCase: activitySettings?.letterCase ?? LetterCase.uppercase,
      initialLetterPromptMode:
          activitySettings?.letterPromptMode ?? LetterPromptMode.letterName,
      initialNumberRange:
          activitySettings?.numberRange ?? NumberRange.oneToFive,
      playEntryChime: widget.playEntryChime,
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

  CountPlayGame _createCountPlayGame() {
    final controller = CountPlayController(
      audio: widget.audio,
      voice: widget.voice,
      clock: widget.clock,
      parentSettings: widget.parentSettings,
      initialRange: widget.activitySettings?.numberRange ?? NumberRange.oneToFive,
      playEntryChime: widget.playEntryChime,
    );
    controller.addListener(_onControllerChanged);
    _countPlayController = controller;
    return CountPlayGame(
      controller: controller,
      activity: widget.activity,
      parentSettings: widget.parentSettings,
      audio: widget.audio,
    );
  }

  void _disposeOwnedControllers() {
    final find = _findController;
    if (find != null) {
      find.removeListener(_onControllerChanged);
      find.dispose();
      _findController = null;
    }
    final countPlay = _countPlayController;
    if (countPlay != null) {
      countPlay.removeListener(_onControllerChanged);
      countPlay.dispose();
      _countPlayController = null;
    }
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
    if (oldWidget.activitySettings != widget.activitySettings) {
      oldWidget.activitySettings?.removeListener(_onActivitySettingsChanged);
      widget.activitySettings?.addListener(_onActivitySettingsChanged);
    }
    if (oldWidget.activity.id != widget.activity.id ||
        oldWidget.game != widget.game ||
        oldWidget.parentSettings != widget.parentSettings ||
        oldWidget.audio != widget.audio ||
        oldWidget.voice != widget.voice ||
        oldWidget.clock != widget.clock) {
      _game = _createOrAttachGame();
      if (widget.isPaused) {
        _pauseActiveController();
      }
      return;
    }

    if (!oldWidget.isPaused && widget.isPaused) {
      _pauseActiveController();
    } else if (oldWidget.isPaused && !widget.isPaused) {
      _resumeActiveController();
      _syncActivitySettings();
    } else if (oldWidget.activitySettings != widget.activitySettings &&
        !widget.isPaused) {
      _syncActivitySettings();
    }
  }

  void _onActivitySettingsChanged() {
    if (widget.isPaused) return;
    _syncActivitySettings();
  }

  void _syncActivitySettings() {
    final settings = widget.activitySettings;
    if (settings == null) return;
    _findController?.setLetterCase(settings.letterCase);
    _findController?.setLetterPromptMode(settings.letterPromptMode);
    _findController?.setNumberRange(settings.numberRange);
    _countPlayController?.setNumberRange(settings.numberRange);
  }

  void _pauseActiveController() {
    if (_findController != null) {
      _findController!.pause();
      return;
    }
    if (_countPlayController != null) {
      _countPlayController!.pause();
      return;
    }
    _speakSerial++;
    _internalSpeaking = false;
    unawaited(widget.voice.stop());
  }

  void _resumeActiveController() {
    _findController?.resume();
    _countPlayController?.resume();
  }

  void _onParentSettingsChanged() {
    if (_findController == null &&
        _countPlayController == null &&
        widget.parentSettings.windDownActive) {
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
        ActivityId.coloring => const LetterNamePromptCue('A'),
        ActivityId.letterFind => const LetterNamePromptCue('A'),
        ActivityId.numberFind => const NumberFindPromptCue(4),
        ActivityId.countPlay => const CountPlayPromptCue(4),
      };

  void _handleReplayPrompt() {
    final game = _game;
    if (game == null || game.isSleeping) return;
    if (widget.onReplayPrompt != null) {
      widget.onReplayPrompt!();
      return;
    }
    if (_findController != null) {
      _findController!.replayPrompt();
      return;
    }
    if (_countPlayController != null) {
      _countPlayController!.replayPrompt();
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
    widget.activitySettings?.removeListener(_onActivitySettingsChanged);
    _disposeOwnedControllers();
    unawaited(widget.voice.stop());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.activity.id == ActivityId.coloring && widget.game == null) {
      return Scaffold(
        body: Stack(
          children: [
            Positioned.fill(
              child: ColoringStage(
                key: const ValueKey(ActivityId.coloring),
                activity: widget.activity,
                clock: widget.clock,
                parentSettings: widget.parentSettings,
                audio: widget.audio,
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
          ],
        ),
      );
    }

    final game = _game!;
    final isSleeping = game.isSleeping;
    final speaking = !isSleeping &&
        (widget.isSpeaking ??
            _findController?.isSpeaking ??
            _countPlayController?.isSpeaking ??
            _internalSpeaking);

    return Scaffold(
      body: Stack(
        children: [
          Positioned.fill(
            child: Listener(
              behavior: HitTestBehavior.opaque,
              onPointerDown: (event) => game.handleStagePointerDown(
                event.pointer,
                event.localPosition,
              ),
              onPointerMove: (event) => game.handleStagePointerMove(
                event.pointer,
                event.localPosition,
              ),
              onPointerUp: (event) => game.handleStagePointerUp(
                event.pointer,
                event.localPosition,
              ),
              onPointerCancel: (event) =>
                  game.handleStagePointerCancel(event.pointer),
              child: GameWidget<PlayboxActivityGame>(game: game),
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
