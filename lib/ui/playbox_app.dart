import 'dart:async';

import 'package:flutter/material.dart';
import 'package:playbox/controllers/parent_settings_controller.dart';
import 'package:playbox/controllers/playbox_controller.dart';
import 'package:playbox/ports/audio_port.dart';
import 'package:playbox/ports/clock.dart';
import 'package:playbox/ports/rive_actor_port.dart';
import 'package:playbox/ports/routed_audio_port.dart';
import 'package:playbox/ports/screen_scoped_audio_port.dart';
import 'package:playbox/ports/settings_store.dart';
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
  });

  final AudioPort audio;
  final Clock clock;
  final SettingsStore settings;

  /// Supplies Rive files for Actors.
  final RiveActorPort riveActors;

  @override
  State<PlayboxApp> createState() => _PlayboxAppState();
}

class _PlayboxAppState extends State<PlayboxApp> with WidgetsBindingObserver {
  late ParentSettingsController _parentSettings;
  late RoutedAudioPort _routedAudio;
  late ScreenScopedAudioPort _screenAudio;
  late PlayboxController _controller;
  Timer? _windDownTimer;
  bool _parentCornerOpen = false;
  bool _reduceMotion = false;
  bool _precached = false;
  int _screenSerial = 0;
  WorldId? _lastActiveWorldId;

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
    _routedAudio = RoutedAudioPort(
      delegate: widget.audio,
      settings: _parentSettings,
    );
    _controller = PlayboxController(
      audio: _routedAudio,
      parentSettings: _parentSettings,
    );
    _lastActiveWorldId = _controller.activeWorld?.id;
    _screenAudio = _scopedAudio();
    _controller.addListener(_onActiveWorldChanged);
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

  void _onActiveWorldChanged() {
    final activeWorldId = _controller.activeWorld?.id;
    if (activeWorldId == _lastActiveWorldId) return;
    setState(() {
      _lastActiveWorldId = activeWorldId;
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
    for (final path in WorldAssets.homeHubImageAssetPaths) {
      unawaited(precacheImage(AssetImage(path), context));
    }
  }

  void _disposeControllers() {
    _controller.removeListener(_onActiveWorldChanged);
    _controller.dispose();
    _parentSettings.dispose();
  }

  @override
  void didUpdateWidget(covariant PlayboxApp oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.audio != widget.audio ||
        oldWidget.clock != widget.clock ||
        oldWidget.settings != widget.settings) {
      final previousWorldId = _lastActiveWorldId;
      _disposeControllers();
      _initControllers();
      if (previousWorldId != _lastActiveWorldId) _advanceScreen();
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
                final activeWorld = _controller.activeWorld;
                final Widget screen;
                if (activeWorld == null) {
                  screen = ListenableBuilder(
                    listenable: _parentSettings,
                    builder: (context, _) => HomeHubView(
                      worlds: _controller.worlds,
                      onSelectWorld: _controller.enterWorld,
                      windDownActive: _parentSettings.windDownActive,
                      reduceMotion: _reduceMotion,
                    ),
                  );
                } else {
                  screen = WorldStageView(
                    world: activeWorld,
                    clock: widget.clock,
                    parentSettings: _parentSettings,
                    audio: _screenAudio,
                    onReturnHome: _controller.returnToHomeHub,
                    riveActors: widget.riveActors,
                  );
                }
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
                onClose: _closeParentCorner,
              ),
            ),
        ],
      ),
    );
  }
}
