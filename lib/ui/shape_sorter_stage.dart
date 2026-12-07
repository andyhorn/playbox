import 'package:flutter/material.dart';
import 'package:playbox/controllers/parent_settings_controller.dart';
import 'package:playbox/flame/world_stage_primitives.dart' as stage;
import 'package:playbox/ports/audio_port.dart';
import 'package:playbox/ports/clock.dart';
import 'package:playbox/worlds/world_assets.dart';
import 'package:playbox/worlds/world_definition.dart';

/// Hosts the Shape Sorter Activity stage backed by shared Playbox shell ports.
class ShapeSorterStage extends StatefulWidget {
  /// Creates a Shape Sorter stage widget for [world] and shared shell ports.
  const ShapeSorterStage({
    super.key,
    required this.world,
    required this.clock,
    required this.parentSettings,
    required this.audio,
  });

  /// Shape Sorter metadata supplying daytime sky and board surface colors.
  final WorldDefinition world;

  /// Clock used for celebration and Activity stage timers.
  final Clock clock;

  /// App-wide parent settings controlling Quiet Mode and Wind-Down sleep.
  final ParentSettingsController parentSettings;

  /// Routed audio port for snap, hint, bounce, celebration, and sleep cues.
  final AudioPort audio;

  @override
  State<ShapeSorterStage> createState() => _ShapeSorterStageState();
}

class _ShapeSorterStageState extends State<ShapeSorterStage> {
  bool _nextSleepCueIsChime = false;

  void _handleTapDown() {
    if (!widget.parentSettings.windDownActive) return;
    final cue = _nextSleepCueIsChime
        ? SoundCue.windDownChime
        : SoundCue.windDownYawn;
    _nextSleepCueIsChime = !_nextSleepCueIsChime;
    widget.audio.play(cue, intensity: SoundIntensity.standard);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.parentSettings,
      builder: (context, _) {
        final sleeping = widget.parentSettings.windDownActive;
        final skyColor = sleeping ? stage.nightSkyColor : widget.world.skyColor;
        final groundColor = sleeping
            ? stage.dimGroundForWindDown(widget.world.groundColor)
            : widget.world.groundColor;

        return Listener(
          behavior: HitTestBehavior.opaque,
          onPointerDown: (_) => _handleTapDown(),
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [skyColor, groundColor],
                stops: const [0.7, 0.7],
              ),
            ),
            child: Center(
              child: Opacity(
                opacity: sleeping ? 0.55 : 1.0,
                child: Image.asset(
                  WorldAssets.homeCardImageAsset(widget.world.id),
                  width: 240,
                  height: 240,
                  fit: BoxFit.contain,
                  gaplessPlayback: true,
                  excludeFromSemantics: true,
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
