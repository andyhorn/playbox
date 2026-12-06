import 'dart:ui';

import 'package:playbox/ports/audio_port.dart';

/// Identifiers for interactive Toys inside a World.
enum ToyId {
  fireTruck,
  waterHose,
  ladder,
  excavator,
  dumpTruck,
  crane,
}

/// Identifiers for fixed Hotspots inside a World.
enum HotspotId {
  popupFlames,
  catInTree,
  fireHydrant,
  dirtMounds,
  blockPad,
  trafficCone,
}

/// Visual effect kinds emitted by [WorldController] for the Flame canvas.
enum WorldEffectType {
  fireTruckLights,
  waterSpray,
  flamesExtinguished,
  catRescue,
  hydrantSplash,
  dirtPuff,
  dumpTruckLoad,
  dumpTruckTip,
  blockStacked,
  blocksKnocked,
  coneWobble,
  sleepyZzz,
}

/// Strategy describing how a proximity [PairingRule] updates state.
enum PairingKind {
  /// Marks an active Hotspot resolved (optional cooldown) and adjusts its count.
  resolveHotspot,

  /// Transfers one uncovered item from Hotspot count into the paired Toy's load.
  transferToToy,

  /// Increments a Hotspot's bounded count (e.g., stacking blocks) while active.
  incrementHotspotCount,
}

/// Declarative tween played when a Toy or Hotspot enters a reaction state.
enum ReactionAnimation {
  none,
  bounce,
  wobble,
}

/// Sound cue bundled with its [SoundIntensity] category.
class SoundSpec {
  const SoundSpec({
    required this.cue,
    this.intensity = SoundIntensity.standard,
  });

  /// Audio cue identifier to play.
  final SoundCue cue;

  /// Quiet Mode intensity classification.
  final SoundIntensity intensity;
}

/// Transient visual effect triggered by a Toy or Hotspot interaction.
class WorldEffectEvent {
  const WorldEffectEvent({
    required this.type,
    required this.position,
    this.targetPosition,
  });

  /// Visual effect type to spawn.
  final WorldEffectType type;

  /// Origin coordinate in virtual World space.
  final Offset position;

  /// Optional paired Hotspot coordinate in virtual World space.
  final Offset? targetPosition;
}

/// Declarative definition for a draggable/tappable Toy inside a World.
class ToyDefinition {
  const ToyDefinition({
    required this.id,
    required this.initialPosition,
    required this.size,
    this.tapSound,
    this.tapEffect,
    this.reactionDuration = const Duration(milliseconds: 1800),
    this.canRaise = false,
    this.raisedPairingOffset = Offset.zero,
    this.tapChecksPairings = false,
    this.maxLoad = 0,
    this.tapClearsLoad = false,
    this.tapResetsHotspotId,
    this.reactionAnimation = ReactionAnimation.none,
  });

  /// Identifier of this Toy.
  final ToyId id;

  /// Starting center position in virtual World coordinates.
  final Offset initialPosition;

  /// Hitbox and visual footprint in virtual World coordinates.
  final Size size;

  /// Optional sound played when tapped while awake.
  final SoundSpec? tapSound;

  /// Optional visual effect emitted when tapped while awake.
  final WorldEffectType? tapEffect;

  /// How long transient tap reaction state remains active.
  final Duration reactionDuration;

  /// Whether tapping toggles a raised/extended posture.
  final bool canRaise;

  /// Extra reach offset checked for Hotspot pairings when raised.
  final Offset raisedPairingOffset;

  /// Whether tapping also checks nearby Hotspot pairings from current position.
  final bool tapChecksPairings;

  /// Maximum carried item count accepted by this Toy.
  final int maxLoad;

  /// Whether tapping empties carried cargo (e.g., tipping a truck bed).
  final bool tapClearsLoad;

  /// Optional Hotspot whose accumulated count resets when this Toy is tapped.
  final HotspotId? tapResetsHotspotId;

  /// Tween animation played when entering reaction state.
  final ReactionAnimation reactionAnimation;
}

/// Declarative definition for a fixed interactive Hotspot inside a World.
class HotspotDefinition {
  const HotspotDefinition({
    required this.id,
    required this.position,
    required this.size,
    this.pairingRadius = 150,
    this.tapSound,
    this.tapEffect,
    this.cooldownDuration,
    this.reactionDuration = const Duration(milliseconds: 900),
    this.maxCount = 0,
    this.resetCountOnTap = false,
    this.reactionAnimation = ReactionAnimation.none,
  });

  /// Identifier of this Hotspot.
  final HotspotId id;

  /// Fixed center position in virtual World coordinates.
  final Offset position;

  /// Hitbox and visual footprint in virtual World coordinates.
  final Size size;

  /// Forgiving radial threshold for Toy-to-Hotspot pairings.
  final double pairingRadius;

  /// Optional sound played when tapped while awake.
  final SoundSpec? tapSound;

  /// Optional visual effect emitted when tapped while awake.
  final WorldEffectType? tapEffect;

  /// Optional cooldown before a resolved Hotspot reactivates.
  final Duration? cooldownDuration;

  /// How long transient tap/pair reaction state remains active.
  final Duration reactionDuration;

  /// Maximum accumulated item or block count stored by this Hotspot.
  final int maxCount;

  /// Whether tapping resets [HotspotState.count] to zero and triggers tap feedback.
  final bool resetCountOnTap;

  /// Tween animation played when entering reaction state.
  final ReactionAnimation reactionAnimation;
}

/// Declarative rule pairing a Toy proximity gesture with an active Hotspot.
class PairingRule {
  const PairingRule({
    required this.toyId,
    required this.hotspotId,
    required this.sound,
    required this.effects,
    this.kind = PairingKind.resolveHotspot,
    this.hotspotCountDelta = 0,
    this.requireReentry = false,
  });

  /// Source Toy that triggers this pairing.
  final ToyId toyId;

  /// Target Hotspot resolved by this pairing.
  final HotspotId hotspotId;

  /// Audio feedback played on pairing.
  final SoundSpec sound;

  /// Visual effects emitted on pairing.
  final List<WorldEffectType> effects;

  /// State-transition strategy applied when proximity matches.
  final PairingKind kind;

  /// Bounded delta applied to the paired Hotspot's item/block count.
  final int hotspotCountDelta;

  /// Whether the Toy must leave and re-enter proximity before firing again.
  final bool requireReentry;
}
