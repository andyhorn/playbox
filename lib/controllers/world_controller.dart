import 'dart:async';
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:playbox/controllers/parent_settings_controller.dart';
import 'package:playbox/ports/audio_port.dart';
import 'package:playbox/ports/clock.dart';
import 'package:playbox/ports/settings_store.dart';
import 'package:playbox/worlds/sandbox_definition.dart';
import 'package:playbox/worlds/world_definition.dart';

/// Observable runtime state for a Toy inside an active World.
class ToyState {
  const ToyState({
    required this.definition,
    required this.position,
    this.isReacting = false,
    this.isRaised = false,
    this.loadCount = 0,
    this.reactionEndsAt,
  });

  /// Static definition for this Toy.
  final ToyDefinition definition;

  /// Current clamped center coordinate in virtual World space.
  final Offset position;

  /// Whether a transient visual reaction (e.g., flashing lights) is active.
  final bool isReacting;

  /// Whether an extendable Toy (e.g., Ladder) is currently raised.
  final bool isRaised;

  /// Number of carried items loaded onto this Toy (e.g., rocks/bones).
  final int loadCount;

  /// Timestamp when [isReacting] automatically clears.
  final DateTime? reactionEndsAt;

  /// Returns a copy of this state with updated fields.
  ToyState copyWith({
    Offset? position,
    bool? isReacting,
    bool? isRaised,
    int? loadCount,
    DateTime? reactionEndsAt,
    bool clearReactionEndsAt = false,
  }) {
    return ToyState(
      definition: definition,
      position: position ?? this.position,
      isReacting: isReacting ?? this.isReacting,
      isRaised: isRaised ?? this.isRaised,
      loadCount: loadCount ?? this.loadCount,
      reactionEndsAt:
          clearReactionEndsAt ? null : (reactionEndsAt ?? this.reactionEndsAt),
    );
  }
}

/// Observable runtime state for a Hotspot inside an active World.
class HotspotState {
  const HotspotState({
    required this.definition,
    this.isActive = true,
    this.isReacting = false,
    this.count = 0,
    this.cooldownEndsAt,
    this.reactionEndsAt,
  });

  /// Static definition for this Hotspot.
  final HotspotDefinition definition;

  /// Whether the Hotspot is active and ready for pairing (not on cooldown).
  final bool isActive;

  /// Whether a transient visual reaction (e.g., hydrant bounce) is active.
  final bool isReacting;

  /// Accumulated item or block count (e.g., uncovered rocks or stacked blocks).
  final int count;

  /// Timestamp when an inactive Hotspot resets back to [isActive].
  final DateTime? cooldownEndsAt;

  /// Timestamp when [isReacting] automatically clears.
  final DateTime? reactionEndsAt;

  /// Returns a copy of this state with updated fields.
  HotspotState copyWith({
    bool? isActive,
    bool? isReacting,
    int? count,
    DateTime? cooldownEndsAt,
    bool clearCooldownEndsAt = false,
    DateTime? reactionEndsAt,
    bool clearReactionEndsAt = false,
  }) {
    return HotspotState(
      definition: definition,
      isActive: isActive ?? this.isActive,
      isReacting: isReacting ?? this.isReacting,
      count: count ?? this.count,
      cooldownEndsAt:
          clearCooldownEndsAt ? null : (cooldownEndsAt ?? this.cooldownEndsAt),
      reactionEndsAt:
          clearReactionEndsAt ? null : (reactionEndsAt ?? this.reactionEndsAt),
    );
  }
}

/// Pure Dart controller for an active World's simulation state and viewport bounds.
class WorldController extends ChangeNotifier {
  WorldController({
    required this.definition,
    required this.settings,
    this._parentSettings,
    this._audio = const SilentAudioPort(),
    this._clock = const SystemClock(),
  })  : _wasSleeping = _parentSettings?.windDownActive ?? false,
        _toys = {
          for (final toy in definition.toys)
            toy.id: ToyState(
              definition: toy,
              position: toy.initialPosition,
            ),
        },
        _hotspots = {
          for (final hotspot in definition.hotspots)
            hotspot.id: HotspotState(definition: hotspot),
        } {
    _parentSettings?.addListener(_handleParentSettingsChanged);
  }

  final WorldDefinition definition;
  final SettingsStore settings;
  final ParentSettingsController? _parentSettings;
  final AudioPort _audio;
  final Clock _clock;

  final Map<ToyId, ToyState> _toys;
  final Map<HotspotId, HotspotState> _hotspots;
  final Set<(ToyId, HotspotId)> _engagedPairs = {};
  final StreamController<WorldEffectEvent> _effectsController =
      StreamController<WorldEffectEvent>.broadcast(sync: true);

  bool _wasSleeping;
  bool _nextSleepCueIsChime = false;
  DateTime? _lastDragSleepCueAt;

  /// Fixed virtual landscape viewport size for the World canvas.
  Size get viewportSize =>
      Size(definition.virtualWidth, definition.virtualHeight);

  /// Virtual coordinate bounds `(0, 0, virtualWidth, virtualHeight)`.
  Rect get bounds =>
      Rect.fromLTWH(0, 0, definition.virtualWidth, definition.virtualHeight);

  /// Whether Wind-Down has dimmed the World and put Toys to sleep.
  bool get isSleeping => _parentSettings?.windDownActive ?? false;

  /// All Toy states configured for this World.
  Iterable<ToyState> get toys => _toys.values;

  /// All Hotspot states configured for this World.
  Iterable<HotspotState> get hotspots => _hotspots.values;

  /// Broadcast stream of transient visual effects emitted by interactions.
  Stream<WorldEffectEvent> get effects => _effectsController.stream;

  /// Returns the current runtime state for Toy [id].
  ToyState toy(ToyId id) {
    final state = _toys[id];
    if (state == null) {
      throw StateError('Unknown Toy $id in World ${definition.id}');
    }
    return state;
  }

  /// Returns the current runtime state for Hotspot [id].
  HotspotState hotspot(HotspotId id) {
    final state = _hotspots[id];
    if (state == null) {
      throw StateError('Unknown Hotspot $id in World ${definition.id}');
    }
    return state;
  }

  /// Moves [id] toward [targetPosition], clamping within scene bounds.
  void moveToy(ToyId id, Offset targetPosition) {
    final current = toy(id);
    if (isSleeping) {
      final now = _clock.now();
      if (_lastDragSleepCueAt == null ||
          now.difference(_lastDragSleepCueAt!) >= const Duration(seconds: 1)) {
        _lastDragSleepCueAt = now;
        interactDuringSleep(position: current.position);
      }
      return;
    }

    final clamped = _clampToBounds(targetPosition, current.definition.size);
    if (clamped == current.position) return;

    final updated = current.copyWith(position: clamped);
    _toys[id] = updated;
    _checkPairings(updated);
    notifyListeners();
  }

  /// Handles a tap on Toy [id], triggering its configured reaction and cue.
  void tapToy(ToyId id) {
    final current = toy(id);
    if (isSleeping) {
      interactDuringSleep(position: current.position);
      return;
    }

    final now = _clock.now();
    final nextRaised =
        current.definition.canRaise ? !current.isRaised : current.isRaised;
    final resetTargetId = current.definition.tapResetsHotspotId;
    final resetTarget = resetTargetId == null ? null : hotspot(resetTargetId);
    final didResetTarget =
        resetTarget != null && resetTarget.count > 0;

    final hasTapBehavior = current.definition.tapSound != null ||
        current.definition.tapEffect != null ||
        current.definition.canRaise ||
        current.definition.tapChecksPairings ||
        didResetTarget;
    if (!hasTapBehavior) return;

    final updated = current.copyWith(
      isReacting: current.definition.tapEffect != null ||
          current.definition.tapSound != null ||
          didResetTarget,
      isRaised: nextRaised,
      loadCount: current.definition.tapClearsLoad ? 0 : current.loadCount,
      reactionEndsAt: now.add(current.definition.reactionDuration),
    );
    _toys[id] = updated;

    _emitFeedback(
      current.definition.tapSound,
      current.definition.tapEffect,
      current.position,
    );

    if (didResetTarget) {
      _resetHotspotCount(resetTarget, now);
    }

    if (nextRaised || current.definition.tapChecksPairings) {
      _checkPairings(updated);
    }
    notifyListeners();
  }

  /// Handles a tap on Hotspot [id], triggering its configured reaction and cue.
  void tapHotspot(HotspotId id) {
    final current = hotspot(id);
    if (isSleeping) {
      interactDuringSleep(position: current.definition.position);
      return;
    }

    final now = _clock.now();
    if (current.definition.resetCountOnTap) {
      if (current.count <= 0) return;
      _resetHotspotCount(current, now);
      notifyListeners();
      return;
    }

    final sound = current.definition.tapSound;
    final effect = current.definition.tapEffect;
    if (sound == null && effect == null) return;

    _hotspots[id] = current.copyWith(
      isReacting: true,
      reactionEndsAt: now.add(current.definition.reactionDuration),
    );
    _emitFeedback(sound, effect, current.definition.position);
    notifyListeners();
  }

  /// Advances time-based Toy reactions and Hotspot cooldowns against [Clock].
  void tick() {
    final now = _clock.now();
    var changed = false;

    for (final entry in _toys.entries.toList()) {
      final next = _tickToy(entry.value, now);
      if (next != null) {
        _toys[entry.key] = next;
        changed = true;
      }
    }

    for (final entry in _hotspots.entries.toList()) {
      final next = _tickHotspot(entry.value, now);
      if (next != null) {
        _hotspots[entry.key] = next;
        changed = true;
      }
    }

    if (changed) {
      notifyListeners();
    }
  }

  /// Handles a child interaction while the World is in Wind-Down sleep mode.
  void interactDuringSleep({Offset? position}) {
    if (!isSleeping) return;
    final cue =
        _nextSleepCueIsChime ? SoundCue.windDownChime : SoundCue.windDownYawn;
    _nextSleepCueIsChime = !_nextSleepCueIsChime;
    _audio.play(cue, intensity: SoundIntensity.standard);
    _effectsController.add(
      WorldEffectEvent(
        type: WorldEffectType.sleepyZzz,
        position: position ?? Offset(bounds.width / 2, bounds.height / 2),
      ),
    );
  }

  ToyState? _tickToy(ToyState state, DateTime now) {
    if (!state.isReacting || !_isExpired(state.reactionEndsAt, now)) {
      return null;
    }
    return state.copyWith(isReacting: false, clearReactionEndsAt: true);
  }

  HotspotState? _tickHotspot(HotspotState state, DateTime now) {
    final reactionExpired =
        state.isReacting && _isExpired(state.reactionEndsAt, now);
    final cooldownExpired =
        !state.isActive && _isExpired(state.cooldownEndsAt, now);
    if (!reactionExpired && !cooldownExpired) return null;

    return state.copyWith(
      isReacting: reactionExpired ? false : state.isReacting,
      clearReactionEndsAt: reactionExpired,
      isActive: cooldownExpired ? true : state.isActive,
      clearCooldownEndsAt: cooldownExpired,
    );
  }

  bool _isExpired(DateTime? deadline, DateTime now) {
    return deadline != null && !now.isBefore(deadline);
  }

  void _emitFeedback(
    SoundSpec? sound,
    WorldEffectType? effect,
    Offset position, {
    Offset? targetPosition,
  }) {
    if (sound != null) {
      _audio.play(sound.cue, intensity: sound.intensity);
    }
    if (effect != null) {
      _effectsController.add(
        WorldEffectEvent(
          type: effect,
          position: position,
          targetPosition: targetPosition,
        ),
      );
    }
  }

  void _resetHotspotCount(HotspotState current, DateTime now) {
    _hotspots[current.definition.id] = current.copyWith(
      count: 0,
      isReacting: true,
      reactionEndsAt: now.add(current.definition.reactionDuration),
    );
    _emitFeedback(
      current.definition.tapSound,
      current.definition.tapEffect,
      current.definition.position,
    );
  }

  void _checkPairings(ToyState toyState) {
    final now = _clock.now();
    var currentToy = toyState;
    final toyPosition = currentToy.position;
    final raisedOffset = currentToy.definition.raisedPairingOffset;
    final probePositions = [
      toyPosition,
      if (currentToy.isRaised && raisedOffset != Offset.zero)
        toyPosition + raisedOffset,
    ];

    for (final rule in definition.pairings) {
      if (rule.toyId != currentToy.definition.id) continue;
      final target = _hotspots[rule.hotspotId];
      if (target == null) continue;

      final matches = probePositions.any(
        (probe) =>
            (probe - target.definition.position).distance <=
            target.definition.pairingRadius,
      );
      final pairKey = (rule.toyId, rule.hotspotId);
      if (!matches) {
        _engagedPairs.remove(pairKey);
        continue;
      }
      if (rule.requireReentry && !_engagedPairs.add(pairKey)) {
        continue;
      }

      final updatedToy = _applyPairing(rule, currentToy, target, now);
      if (updatedToy != null) {
        currentToy = updatedToy;
      }
    }
  }

  ToyState? _applyPairing(
    PairingRule rule,
    ToyState currentToy,
    HotspotState target,
    DateTime now,
  ) {
    var nextToy = currentToy;
    final HotspotState nextHotspot;
    final reactionEndsAt = now.add(target.definition.reactionDuration);

    switch (rule.kind) {
      case PairingKind.resolveHotspot:
        if (!target.isActive) return null;
        final cooldown = target.definition.cooldownDuration;
        final nextCount = target.definition.maxCount > 0
            ? (target.count + rule.hotspotCountDelta)
                .clamp(0, target.definition.maxCount)
            : target.count;
        nextHotspot = target.copyWith(
          isActive: cooldown == null,
          isReacting: true,
          count: nextCount,
          cooldownEndsAt: cooldown == null ? null : now.add(cooldown),
          reactionEndsAt: reactionEndsAt,
        );
      case PairingKind.transferToToy:
        if (target.count <= 0 ||
            currentToy.loadCount >= currentToy.definition.maxLoad) {
          return null;
        }
        nextHotspot = target.copyWith(
          count: target.count - 1,
          isReacting: true,
          reactionEndsAt: reactionEndsAt,
        );
        nextToy = currentToy.copyWith(loadCount: currentToy.loadCount + 1);
        _toys[nextToy.definition.id] = nextToy;
      case PairingKind.incrementHotspotCount:
        if (!target.isActive || target.count >= target.definition.maxCount) {
          return null;
        }
        nextHotspot = target.copyWith(
          isReacting: true,
          count: (target.count + rule.hotspotCountDelta)
              .clamp(0, target.definition.maxCount),
          reactionEndsAt: reactionEndsAt,
        );
        nextToy = currentToy.copyWith(
          isReacting: true,
          reactionEndsAt: now.add(currentToy.definition.reactionDuration),
        );
        _toys[nextToy.definition.id] = nextToy;
    }

    _hotspots[rule.hotspotId] = nextHotspot;
    _emitFeedback(rule.sound, null, nextToy.position);
    for (final effect in rule.effects) {
      _emitFeedback(
        null,
        effect,
        nextToy.position,
        targetPosition: target.definition.position,
      );
    }
    return nextToy;
  }

  Offset _clampToBounds(Offset position, Size size) {
    final halfWidth = size.width / 2;
    final halfHeight = size.height / 2;
    final clampedX =
        position.dx.clamp(halfWidth, bounds.width - halfWidth).toDouble();
    final clampedY =
        position.dy.clamp(halfHeight, bounds.height - halfHeight).toDouble();
    return Offset(clampedX, clampedY);
  }

  void _handleParentSettingsChanged() {
    final sleepingNow = isSleeping;
    if (sleepingNow == _wasSleeping) return;
    _wasSleeping = sleepingNow;
    if (sleepingNow) {
      for (final entry in _toys.entries.toList()) {
        _toys[entry.key] = entry.value.copyWith(
          position: entry.value.definition.initialPosition,
          isReacting: false,
          isRaised: false,
          loadCount: 0,
          clearReactionEndsAt: true,
        );
      }
      _engagedPairs.clear();
      _lastDragSleepCueAt = null;
    }
    notifyListeners();
  }

  @override
  void dispose() {
    _parentSettings?.removeListener(_handleParentSettingsChanged);
    _effectsController.close();
    super.dispose();
  }
}
