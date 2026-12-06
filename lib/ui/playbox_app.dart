import 'package:flutter/material.dart';
import 'package:playbox/controllers/playbox_controller.dart';
import 'package:playbox/ports/audio_port.dart';
import 'package:playbox/ports/clock.dart';
import 'package:playbox/ports/settings_store.dart';
import 'package:playbox/ui/home_hub_view.dart';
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
  late PlayboxController _controller;

  @override
  void initState() {
    super.initState();
    _controller = PlayboxController(audio: widget.audio);
  }

  @override
  void didUpdateWidget(covariant PlayboxApp oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.audio != widget.audio) {
      _controller.dispose();
      _controller = PlayboxController(audio: widget.audio);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Playbox',
      debugShowCheckedModeBanner: false,
      home: ListenableBuilder(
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
            onReturnHome: _controller.returnToHomeHub,
          );
        },
      ),
    );
  }
}
