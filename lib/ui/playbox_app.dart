import 'dart:async';

import 'package:flutter/material.dart';
import 'package:playbox/activities/activity_assets.dart';
import 'package:playbox/activities/activity_definition.dart';
import 'package:playbox/config/dev_flags.dart';
import 'package:playbox/controllers/activity_settings_controller.dart';
import 'package:playbox/controllers/ambient_soundscape_controller.dart';
import 'package:playbox/controllers/move_and_go_controller.dart';
import 'package:playbox/controllers/parent_settings_controller.dart';
import 'package:playbox/controllers/playbox_controller.dart';
import 'package:playbox/ports/ambient_port.dart';
import 'package:playbox/ports/app_version_port.dart';
import 'package:playbox/ports/audio_port.dart';
import 'package:playbox/ports/clock.dart';
import 'package:playbox/ports/rive_actor_port.dart';
import 'package:playbox/ports/routed_audio_port.dart';
import 'package:playbox/ports/routed_voice_port.dart';
import 'package:playbox/ports/screen_scoped_audio_port.dart';
import 'package:playbox/ports/settings_store.dart';
import 'package:playbox/ports/voice_port.dart';
import 'package:playbox/ui/activity_stage_view.dart';
import 'package:playbox/ui/home_hub_view.dart';
import 'package:playbox/ui/parent_corner_overlay.dart';
import 'package:playbox/ui/parent_gate_button.dart';
import 'package:playbox/ui/storybook_fade.dart';
import 'package:playbox/ui/storybook_palette.dart';
import 'package:playbox/ui/world_stage_view.dart';
import 'package:playbox/worlds/world_assets.dart';
import 'package:playbox/worlds/world_definition.dart';

/// Root Flutter shell for Playbox.
class PlayboxApp extends StatefulWidget {
  const PlayboxApp({
    super.key,
    required this.audio,
    required this.clock,
    required this.settings,
    this.riveActors = const NoRiveActorPort(),
    this.voice = const SilentVoicePort(),
    this.ambient = const SilentAmbientPort(),
    this.devFlags = DevFlags.fromEnvironment,
    this.appVersion,
  });

  final AudioPort audio;
  final Clock clock;
  final SettingsStore settings;

  /// Supplies Rive files for Actors.
  final RiveActorPort riveActors;

  /// Single-channel voice port for spoken Activity Prompts.
  final VoicePort voice;

  /// Looping ambient soundscape bed player.
  final AmbientPort ambient;

  /// Compile-time development flags hiding rough-draft destinations.
  final DevFlags devFlags;

  /// App version shown in Parent Corner, or `null` to hide it.
  final AppVersion? appVersion;

  @override
  State<PlayboxApp> createState() => _PlayboxAppState();
}

class _PlayboxAppState extends State<PlayboxApp> with WidgetsBindingObserver {
  late ParentSettingsController _parentSettings;
  late ActivitySettingsController _activitySettings;
  late RoutedAudioPort _routedAudio;
  late RoutedVoicePort _routedVoice;
  late AmbientPort _ambientPort;
  late AmbientSoundscapeController _soundscape;
  late ScreenScopedAudioPort _screenAudio;
  late PlayboxController _controller;
  Timer? _windDownTimer;
  bool _parentCornerOpen = false;
  bool _reduceMotion = false;
  bool _precached = false;
  int _screenSerial = 0;
  ActiveDestination? _lastActiveDestination;
  MoveAndGoEnvironment _moveAndGoEnvironment = MoveAndGoEnvironment.cityStreet;

  @override
  void initState() {
    super.initState();
    _reduceMotion = _readReduceMotion();
    WidgetsBinding.instance.addObserver(this);
    _initControllers();
    _windDownTimer = Timer.periodic(
      const Duration(seconds: 1),
      (_) => _parentSettings.tick(),
    );
  }

  void _initControllers() {
    _parentSettings = ParentSettingsController(
      settings: widget.settings,
      clock: widget.clock,
    );
    _activitySettings = ActivitySettingsController(settings: widget.settings);
    _routedAudio = RoutedAudioPort(
      delegate: widget.audio,
      settings: _parentSettings,
    );
    _routedVoice = RoutedVoicePort(
      delegate: widget.voice,
      settings: _parentSettings,
    );
    _controller = PlayboxController(
      audio: _routedAudio,
      parentSettings: _parentSettings,
      worlds: [
        for (final world in WorldRegistry.allWorlds)
          if (widget.devFlags.isWorldEnabled(world.id)) world,
      ],
      activities: [
        for (final activity in ActivityRegistry.allActivities)
          if (widget.devFlags.isActivityEnabled(activity.id)) activity,
      ],
    );
    _ambientPort = widget.ambient;
    _soundscape = AmbientSoundscapeController(
      port: _ambientPort,
      settings: _parentSettings,
      playbox: _controller,
    );
    _lastActiveDestination = _controller.activeDestination;
    _screenAudio = _scopedAudio();
    _controller.addListener(_onActiveDestinationChanged);
  }

  ScreenScopedAudioPort _scopedAudio() {
    final serial = _screenSerial;
    return ScreenScopedAudioPort(
      delegate: _routedAudio,
      isCurrent: () => serial == _screenSerial,
    );
  }

  void _advanceScreen() {
    _screenSerial++;
    _screenAudio = _scopedAudio();
  }

  void _onActiveDestinationChanged() {
    final activeDestination = _controller.activeDestination;
    if (activeDestination == _lastActiveDestination) return;
    unawaited(_routedVoice.stop());
    setState(() {
      _lastActiveDestination = activeDestination;
      _advanceScreen();
    });
  }

  bool _readReduceMotion() {
    final features =
        WidgetsBinding.instance.platformDispatcher.accessibilityFeatures;
    return features.reduceMotion || features.disableAnimations;
  }

  @override
  void didChangeAccessibilityFeatures() {
    final reduceMotion = _readReduceMotion();
    if (reduceMotion == _reduceMotion) return;
    setState(() => _reduceMotion = reduceMotion);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_precached) return;
    _precached = true;
    for (final path in [
      WorldAssets.playroomBackdropAsset,
      for (final world in WorldId.values)
        if (widget.devFlags.isWorldEnabled(world))
          WorldAssets.homeCardImageAsset(world),
      WorldAssets.paperGrainAsset,
      if (widget.devFlags.isActivityEnabled(ActivityId.coloring))
        ActivityAssets.homeColoringAsset,
      if (widget.devFlags.isActivityEnabled(ActivityId.countPlay))
        ActivityAssets.homeCountPlayAsset,
    ]) {
      unawaited(precacheImage(AssetImage(path), context));
    }
  }

  void _disposeControllers() {
    _soundscape.dispose();
    _ambientPort.stopAmbient();
    _controller.removeListener(_onActiveDestinationChanged);
    _controller.dispose();
    _routedVoice.dispose();
    _activitySettings.dispose();
    _parentSettings.dispose();
  }

  @override
  void didUpdateWidget(covariant PlayboxApp oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.audio != widget.audio ||
        oldWidget.voice != widget.voice ||
        oldWidget.ambient != widget.ambient ||
        oldWidget.clock != widget.clock ||
        oldWidget.settings != widget.settings ||
        oldWidget.devFlags != widget.devFlags) {
      final previousDestination = _lastActiveDestination;
      _disposeControllers();
      _initControllers();
      if (previousDestination != _lastActiveDestination) _advanceScreen();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _windDownTimer?.cancel();
    _disposeControllers();
    super.dispose();
  }

  void _openParentCorner() {
    unawaited(_routedVoice.stop());
    setState(() => _parentCornerOpen = true);
  }

  void _closeParentCorner() {
    setState(() => _parentCornerOpen = false);
  }

  static Widget _stackScreens(Widget? current, List<Widget> previous) {
    return Stack(fit: StackFit.expand, children: [...previous, ?current]);
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Playbox',
      debugShowCheckedModeBanner: false,
      home: Stack(
        children: [
          Positioned.fill(
            child: ListenableBuilder(
              listenable: _controller,
              builder: (context, _) {
                final activeDestination = _controller.activeDestination;
                final Widget screen = switch (activeDestination) {
                  null => ListenableBuilder(
                      listenable: _parentSettings,
                      builder: (context, _) => HomeHubView(
                        worlds: _controller.worlds,
                        activities: _controller.activities,
                        onSelectWorld: _controller.enterWorld,
                        onSelectActivity: _controller.enterActivity,
                        windDownActive: _parentSettings.windDownActive,
                        reduceMotion: _reduceMotion,
                      ),
                    ),
                  ActiveWorld(:final world) => WorldStageView(
                      world: world,
                      clock: widget.clock,
                      parentSettings: _parentSettings,
                      audio: _screenAudio,
                      onReturnHome: _controller.returnToHomeHub,
                      riveActors: widget.riveActors,
                      moveAndGoEnvironment: _moveAndGoEnvironment,
                      // No setState: the stage already shows the pick, and a
                      // rebuild here would only risk resetting a live game.
                      onMoveAndGoEnvironmentChanged: (environment) =>
                          _moveAndGoEnvironment = environment,
                    ),
                  ActiveActivity(:final activity) => ActivityStageView(
                      activity: activity,
                      clock: widget.clock,
                      parentSettings: _parentSettings,
                      activitySettings: _activitySettings,
                      isPaused: _parentCornerOpen,
                      playEntryChime: false,
                      audio: _screenAudio,
                      voice: _routedVoice,
                      onReturnHome: _controller.returnToHomeHub,
                    ),
                };
                return ColoredBox(
                  color: StorybookPalette.paperCream,
                  child: AnimatedSwitcher(
                    duration: _reduceMotion
                        ? Duration.zero
                        : kStorybookFadeDuration,
                    switchInCurve: const Interval(
                      0.5,
                      1,
                      curve: Curves.easeOut,
                    ),
                    switchOutCurve: const Interval(
                      0.5,
                      1,
                      curve: Curves.easeIn,
                    ),
                    transitionBuilder:
                        StorybookFadeTransition.transitionBuilder,
                    layoutBuilder: _stackScreens,
                    child: KeyedSubtree(
                      key: ValueKey<int>(_screenSerial),
                      child: screen,
                    ),
                  ),
                );
              },
            ),
          ),
          Positioned(
            top: 16,
            right: 16,
            child: SafeArea(
              child: ParentGateButton(
                clock: widget.clock,
                onUnlocked: _openParentCorner,
              ),
            ),
          ),
          if (_parentCornerOpen)
            Positioned.fill(
              child: ParentCornerOverlay(
                settings: _parentSettings,
                activitySettings: _activitySettings,
                devFlags: widget.devFlags,
                appVersion: widget.appVersion,
                onClose: _closeParentCorner,
              ),
            ),
        ],
      ),
    );
  }
}
