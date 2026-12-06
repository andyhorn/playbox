import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:playbox/controllers/world_controller.dart';
import 'package:playbox/flame/playbox_world_game.dart';
import 'package:playbox/ports/clock.dart';
import 'package:playbox/ports/settings_store.dart';
import 'package:playbox/ui/home_hold_button.dart';
import 'package:playbox/worlds/world_definition.dart';

/// Hosts the Flame World canvas alongside the 0.8s Home return button.
class WorldStageView extends StatefulWidget {
  const WorldStageView({
    super.key,
    required this.world,
    required this.clock,
    required this.settings,
    required this.onReturnHome,
  });

  final WorldDefinition world;
  final Clock clock;
  final SettingsStore settings;
  final VoidCallback onReturnHome;

  @override
  State<WorldStageView> createState() => _WorldStageViewState();
}

class _WorldStageViewState extends State<WorldStageView> {
  late WorldController _worldController;
  late PlayboxWorldGame _game;

  @override
  void initState() {
    super.initState();
    _initWorldGame();
  }

  @override
  void didUpdateWidget(covariant WorldStageView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.world.id != widget.world.id ||
        oldWidget.settings != widget.settings) {
      _worldController.dispose();
      _initWorldGame();
    }
  }

  void _initWorldGame() {
    _worldController = WorldController(
      definition: widget.world,
      settings: widget.settings,
    );
    _game = PlayboxWorldGame(controller: _worldController);
  }

  @override
  void dispose() {
    _worldController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          Positioned.fill(
            child: GameWidget<PlayboxWorldGame>(game: _game),
          ),
          Positioned(
            top: 16,
            left: 16,
            child: SafeArea(
              child: HomeHoldButton(
                clock: widget.clock,
                onReturnHome: widget.onReturnHome,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
