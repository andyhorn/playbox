import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:playbox/controllers/construction_controller.dart';
import 'package:playbox/controllers/parent_settings_controller.dart';
import 'package:playbox/flame/construction_game.dart';
import 'package:playbox/flame/construction_vehicles.dart';
import 'package:playbox/ports/audio_port.dart';
import 'package:playbox/ports/clock.dart';
import 'package:playbox/ports/rive_actor_port.dart';
import 'package:playbox/ui/paper_grain_overlay.dart';
import 'package:playbox/ui/storybook_palette.dart';
import 'package:playbox/worlds/world_assets.dart';
import 'package:playbox/worlds/world_definition.dart';

/// Hosts the simplified Dig Site Flame canvas and icon-only toddler controls.
class DigSiteStage extends StatefulWidget {
  /// Creates a Dig Site stage for [world] with shared shell ports.
  const DigSiteStage({
    super.key,
    required this.world,
    required this.clock,
    required this.parentSettings,
    required this.audio,
    this.riveActors = const NoRiveActorPort(),
  });

  /// Dig Site metadata supplying virtual stage size and daytime palette.
  final WorldDefinition world;

  /// Clock used for reaction timing and dirt mound Hotspot regrow timers.
  final Clock clock;

  /// App-wide parent settings controlling Quiet Mode and Wind-Down sleep.
  final ParentSettingsController parentSettings;

  /// Routed audio port for Dig Site vehicle, block, and sleep cues.
  final AudioPort audio;

  /// Supplies Rive files for the vehicle Actors.
  final RiveActorPort riveActors;

  @override
  State<DigSiteStage> createState() => _DigSiteStageState();
}

class _DigSiteStageState extends State<DigSiteStage> {
  late ConstructionController _controller;
  late ConstructionGame _game;

  @override
  void initState() {
    super.initState();
    _initStage();
  }

  @override
  void didUpdateWidget(covariant DigSiteStage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.world.id != widget.world.id ||
        oldWidget.clock != widget.clock ||
        oldWidget.parentSettings != widget.parentSettings ||
        oldWidget.audio != widget.audio ||
        oldWidget.riveActors != widget.riveActors) {
      _controller.dispose();
      _initStage();
    }
  }

  void _initStage() {
    _controller = ConstructionController(
      audio: widget.audio,
      clock: widget.clock,
      parentSettings: widget.parentSettings,
      viewportSize: Size(widget.world.virtualWidth, widget.world.virtualHeight),
    );
    _game = ConstructionGame(
      controller: _controller,
      skyColor: widget.world.skyColor,
      groundColor: widget.world.groundColor,
      riveActors: widget.riveActors,
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _controller,
      builder: (context, _) {
        final compact = MediaQuery.sizeOf(context).height < 500;
        final edgePadding = compact ? 14.0 : 24.0;
        return Stack(
          children: [
            Positioned.fill(
              child: GameWidget<ConstructionGame>(game: _game),
            ),
            const Positioned.fill(child: PaperGrainOverlay()),
            if (!_controller.isSleeping) ...[
              Positioned(
                top: 16,
                left: 0,
                right: 0,
                child: SafeArea(
                  bottom: false,
                  child: Align(
                    alignment: Alignment.topCenter,
                    child: VehicleSwitcherBar(
                      activeVehicle: _controller.activeVehicle,
                      compact: compact,
                      onSelectVehicle: _controller.selectVehicle,
                    ),
                  ),
                ),
              ),
              Positioned(
                left: edgePadding,
                bottom: edgePadding,
                child: SafeArea(
                  top: false,
                  child: DriveControlPad(
                    compact: compact,
                    onDriveChanged: (direction, active) {
                      _controller.setDriving(direction, active: active);
                    },
                  ),
                ),
              ),
              Positioned(
                right: edgePadding,
                bottom: edgePadding,
                child: SafeArea(
                  top: false,
                  child: VehicleActionButton(
                    vehicle: _controller.activeVehicle,
                    isDumpTruckLoaded: _controller.isDumpTruckLoaded,
                    craneStackHeight: _controller.craneStackHeight,
                    compact: compact,
                    onTriggered: _controller.triggerAction,
                  ),
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}

/// Top-center icon-only 3-vehicle picture switcher for Dig Site.
class VehicleSwitcherBar extends StatelessWidget {
  /// Creates a 3-vehicle picture switcher highlighting [activeVehicle].
  const VehicleSwitcherBar({
    super.key,
    required this.activeVehicle,
    required this.compact,
    required this.onSelectVehicle,
  });

  /// Currently selected construction vehicle Toy.
  final ConstructionVehicle activeVehicle;

  /// Whether controls should use compact dimensions on shorter viewports.
  final bool compact;

  /// Called when the child taps a vehicle picture button.
  final ValueChanged<ConstructionVehicle> onSelectVehicle;

  @override
  Widget build(BuildContext context) {
    final gap = compact ? 8.0 : 12.0;
    final padding = compact ? 6.0 : 8.0;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: StorybookPalette.paperCream.withValues(alpha: 0.92),
        borderRadius: BorderRadius.circular(28),
        boxShadow: const [
          BoxShadow(color: StorybookPalette.birchLedge, offset: Offset(0, 3)),
        ],
      ),
      child: Padding(
        padding: EdgeInsets.all(padding),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            VehicleSwitcherButton(
              vehicle: ConstructionVehicle.excavator,
              semanticsLabel: 'Excavator',
              isSelected: activeVehicle == ConstructionVehicle.excavator,
              compact: compact,
              onSelected: () => onSelectVehicle(ConstructionVehicle.excavator),
            ),
            SizedBox(width: gap),
            VehicleSwitcherButton(
              vehicle: ConstructionVehicle.dumpTruck,
              semanticsLabel: 'Dump Truck',
              isSelected: activeVehicle == ConstructionVehicle.dumpTruck,
              compact: compact,
              onSelected: () => onSelectVehicle(ConstructionVehicle.dumpTruck),
            ),
            SizedBox(width: gap),
            VehicleSwitcherButton(
              vehicle: ConstructionVehicle.crane,
              semanticsLabel: 'Crane',
              isSelected: activeVehicle == ConstructionVehicle.crane,
              compact: compact,
              onSelected: () => onSelectVehicle(ConstructionVehicle.crane),
            ),
          ],
        ),
      ),
    );
  }
}

/// Individual icon-only picture button inside [VehicleSwitcherBar].
class VehicleSwitcherButton extends StatelessWidget {
  /// Creates a picture button for [vehicle].
  const VehicleSwitcherButton({
    super.key,
    required this.vehicle,
    required this.semanticsLabel,
    required this.isSelected,
    required this.compact,
    required this.onSelected,
  });

  /// Construction vehicle Toy represented by this picture button.
  final ConstructionVehicle vehicle;

  /// Accessibility label announcing this vehicle button.
  final String semanticsLabel;

  /// Whether [vehicle] is currently the active Dig Site Toy.
  final bool isSelected;

  /// Whether the button should use compact dimensions on shorter viewports.
  final bool compact;

  /// Called immediately when a pointer touches this vehicle button.
  final VoidCallback onSelected;

  @override
  Widget build(BuildContext context) {
    final width = compact ? 68.0 : 88.0;
    final height = compact ? 54.0 : 68.0;
    final assetPath = WorldAssets.imageAssetPath(
      constructionVehicleSpriteFile(vehicle),
    );

    return Semantics(
      button: true,
      selected: isSelected,
      label: semanticsLabel,
      child: Listener(
        behavior: HitTestBehavior.opaque,
        onPointerDown: (_) => onSelected(),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          width: width,
          height: height,
          padding: EdgeInsets.all(compact ? 6 : 8),
          decoration: BoxDecoration(
            color: isSelected
                ? StorybookPalette.marigoldOchre
                : StorybookPalette.warmParchment,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: isSelected
                  ? StorybookPalette.deepWalnut
                  : StorybookPalette.deepWalnut.withValues(alpha: 0.35),
              width: isSelected ? 4 : 2,
            ),
            boxShadow: isSelected
                ? [
                    BoxShadow(
                      color: StorybookPalette.marigoldOchre.withValues(
                        alpha: 0.45,
                      ),
                      blurRadius: 10,
                      offset: const Offset(0, 3),
                    ),
                  ]
                : null,
          ),
          child: Image.asset(
            assetPath,
            fit: BoxFit.contain,
            excludeFromSemantics: true,
          ),
        ),
      ),
    );
  }
}

/// Bottom-left pair of oversized press-and-hold horizontal drive buttons.
class DriveControlPad extends StatelessWidget {
  /// Creates the left/right press-and-hold drive button pair.
  const DriveControlPad({
    super.key,
    required this.compact,
    required this.onDriveChanged,
  });

  /// Whether the drive pad should use compact sizing on shorter viewports.
  final bool compact;

  /// Called when a horizontal drive hold starts or ends for a direction.
  final void Function(DriveDirection direction, bool active) onDriveChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        DriveHoldButton(
          icon: Icons.arrow_back_rounded,
          semanticsLabel: 'Drive Left',
          compact: compact,
          onActiveChanged: (active) =>
              onDriveChanged(DriveDirection.left, active),
        ),
        SizedBox(width: compact ? 12 : 18),
        DriveHoldButton(
          icon: Icons.arrow_forward_rounded,
          semanticsLabel: 'Drive Right',
          compact: compact,
          onActiveChanged: (active) =>
              onDriveChanged(DriveDirection.right, active),
        ),
      ],
    );
  }
}

/// Oversized circular hold button tracking raw pointers for multi-touch safety.
class DriveHoldButton extends StatefulWidget {
  /// Creates a press-and-hold drive button with [icon] and [semanticsLabel].
  const DriveHoldButton({
    super.key,
    required this.icon,
    required this.semanticsLabel,
    required this.compact,
    required this.onActiveChanged,
  });

  /// Arrow icon indicating the drive direction of this button.
  final IconData icon;

  /// Accessibility label announcing this drive button.
  final String semanticsLabel;

  /// Whether the button should use compact sizing on shorter viewports.
  final bool compact;

  /// Called with `true` while at least one pointer holds the button, else `false`.
  final ValueChanged<bool> onActiveChanged;

  @override
  State<DriveHoldButton> createState() => _DriveHoldButtonState();
}

class _DriveHoldButtonState extends State<DriveHoldButton> {
  final Set<int> _activePointers = {};

  void _handlePointerDown(PointerDownEvent event) {
    final wasEmpty = _activePointers.isEmpty;
    _activePointers.add(event.pointer);
    if (wasEmpty) {
      setState(() {});
      widget.onActiveChanged(true);
    }
  }

  void _handlePointerRelease(PointerEvent event) {
    if (!_activePointers.remove(event.pointer)) return;
    if (_activePointers.isEmpty) {
      if (mounted) {
        setState(() {});
      }
      widget.onActiveChanged(false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final pressed = _activePointers.isNotEmpty;
    final buttonSize = widget.compact ? 74.0 : 96.0;
    final iconSize = widget.compact ? 42.0 : 54.0;

    return Semantics(
      button: true,
      label: widget.semanticsLabel,
      child: Listener(
        behavior: HitTestBehavior.opaque,
        onPointerDown: _handlePointerDown,
        onPointerUp: _handlePointerRelease,
        onPointerCancel: _handlePointerRelease,
        child: AnimatedScale(
          scale: pressed ? 0.94 : 1.0,
          duration: const Duration(milliseconds: 80),
          child: _RoundControlFace(
            size: buttonSize,
            color: pressed
                ? StorybookPalette.marigoldOchre
                : StorybookPalette.paperCream.withValues(alpha: 0.92),
            borderWidth: 4,
            pressed: pressed,
            icon: widget.icon,
            iconSize: iconSize,
            iconColor: StorybookPalette.deepWalnut,
          ),
        ),
      ),
    );
  }
}

/// Oversized bottom-right circular Action button with vehicle-specific icon.
class VehicleActionButton extends StatefulWidget {
  /// Creates the vehicle Action button reflecting current vehicle state.
  const VehicleActionButton({
    super.key,
    required this.vehicle,
    required this.isDumpTruckLoaded,
    required this.craneStackHeight,
    required this.compact,
    required this.onTriggered,
  });

  /// Active construction vehicle Toy whose signature action is triggered.
  final ConstructionVehicle vehicle;

  /// Whether the Dump Truck bed is currently loaded with rocks.
  final bool isDumpTruckLoaded;

  /// Current number of blocks stacked beneath the Crane (`0..4`).
  final int craneStackHeight;

  /// Whether the button should use compact sizing on shorter viewports.
  final bool compact;

  /// Called immediately when a pointer presses the Action button.
  final VoidCallback onTriggered;

  @override
  State<VehicleActionButton> createState() => _VehicleActionButtonState();
}

class _VehicleActionButtonState extends State<VehicleActionButton> {
  final Set<int> _activePointers = {};

  void _handlePointerDown(PointerDownEvent event) {
    _activePointers.add(event.pointer);
    setState(() {});
    widget.onTriggered();
  }

  void _handlePointerRelease(PointerEvent event) {
    if (!_activePointers.remove(event.pointer)) return;
    if (mounted) {
      setState(() {});
    }
  }

  IconData _iconForState() {
    return switch (widget.vehicle) {
      ConstructionVehicle.excavator => Icons.construction_rounded,
      ConstructionVehicle.dumpTruck => widget.isDumpTruckLoaded
          ? Icons.upload_rounded
          : Icons.download_rounded,
      ConstructionVehicle.crane =>
        widget.craneStackHeight >= ConstructionController.maxCraneStackHeight
            ? Icons.auto_awesome_rounded
            : Icons.layers_rounded,
    };
  }

  bool get _isAlertState => switch (widget.vehicle) {
    ConstructionVehicle.excavator => false,
    ConstructionVehicle.dumpTruck => widget.isDumpTruckLoaded,
    ConstructionVehicle.crane =>
      widget.craneStackHeight >= ConstructionController.maxCraneStackHeight,
  };

  Color _fillColorForState() {
    if (_isAlertState) return StorybookPalette.terracottaRed;
    return switch (widget.vehicle) {
      ConstructionVehicle.excavator ||
      ConstructionVehicle.dumpTruck => StorybookPalette.marigoldOchre,
      ConstructionVehicle.crane => StorybookPalette.skyWatercolor,
    };
  }

  Color _iconColorForState() => _isAlertState
      ? StorybookPalette.paperCream
      : StorybookPalette.deepWalnut;

  @override
  Widget build(BuildContext context) {
    final pressed = _activePointers.isNotEmpty;
    final buttonSize = widget.compact ? 84.0 : 108.0;
    final iconSize = widget.compact ? 44.0 : 56.0;

    return Semantics(
      button: true,
      label: 'Vehicle Action',
      child: Listener(
        behavior: HitTestBehavior.opaque,
        onPointerDown: _handlePointerDown,
        onPointerUp: _handlePointerRelease,
        onPointerCancel: _handlePointerRelease,
        child: AnimatedScale(
          scale: pressed ? 0.92 : 1.0,
          duration: const Duration(milliseconds: 80),
          child: _RoundControlFace(
            size: buttonSize,
            color: _fillColorForState(),
            borderWidth: 5,
            pressed: pressed,
            icon: _iconForState(),
            iconSize: iconSize,
            iconColor: _iconColorForState(),
          ),
        ),
      ),
    );
  }
}

class _RoundControlFace extends StatelessWidget {
  const _RoundControlFace({
    required this.size,
    required this.color,
    required this.borderWidth,
    required this.pressed,
    required this.icon,
    required this.iconSize,
    required this.iconColor,
  });

  final double size;
  final Color color;
  final double borderWidth;
  final bool pressed;
  final IconData icon;
  final double iconSize;
  final Color iconColor;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        border: Border.all(
          color: StorybookPalette.deepWalnut,
          width: borderWidth,
        ),
        boxShadow: [
          BoxShadow(
            color: StorybookPalette.birchLedge,
            offset: Offset(0, pressed ? 1 : 3),
          ),
        ],
      ),
      child: SizedBox(
        width: size,
        height: size,
        child: Icon(icon, size: iconSize, color: iconColor),
      ),
    );
  }
}
