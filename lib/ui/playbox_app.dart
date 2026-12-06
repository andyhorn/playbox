import 'dart:async';

import 'package:flutter/material.dart';
import 'package:playbox/controllers/parent_settings_controller.dart';
import 'package:playbox/controllers/playbox_controller.dart';
import 'package:playbox/ports/audio_port.dart';
import 'package:playbox/ports/clock.dart';
import 'package:playbox/ports/routed_audio_port.dart';
import 'package:playbox/ports/settings_store.dart';
import 'package:playbox/ui/home_hub_view.dart';
import 'package:playbox/ui/parent_corner_overlay.dart';
import 'package:playbox/ui/parent_gate_button.dart';
import 'package:playbox/ui/world_stage_view.dart';

/// Root Flutter shell for Playbox.
class PlayboxApp extends StatefulWidget {
  const PlayboxApp({
    super.key,
    required this.audio,
    required this.clock,
    required this.settings,
  });

  final AudioPort audio;
  final Clock clock;
  final SettingsStore settings;

  @override
  State<PlayboxApp> createState() => _PlayboxAppState();
}

class _PlayboxAppState extends State<PlayboxApp> {
  late ParentSettingsController _parentSettings;
  late RoutedAudioPort _routedAudio;
  late PlayboxController _controller;
  Timer? _windDownTimer;
  bool _parentCornerOpen = false;

  @override
  void initState() {
    super.initState();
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
  }

  void _disposeControllers() {
    _controller.dispose();
    _parentSettings.dispose();
  }

  @override
  void didUpdateWidget(covariant PlayboxApp oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.audio != widget.audio ||
        oldWidget.clock != widget.clock ||
        oldWidget.settings != widget.settings) {
      _disposeControllers();
      _initControllers();
    }
  }

  @override
  void dispose() {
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
                if (activeWorld == null) {
                  return HomeHubView(
                    worlds: _controller.worlds,
                    onSelectWorld: _controller.enterWorld,
                  );
                }
                return WorldStageView(
                  world: activeWorld,
                  clock: widget.clock,
                  settings: widget.settings,
                  parentSettings: _parentSettings,
                  audio: _routedAudio,
                  onReturnHome: _controller.returnToHomeHub,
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
