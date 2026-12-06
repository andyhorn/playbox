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

  /// Timestamp when [isReacting] automatically clears.
  final DateTime? reactionEndsAt;

  /// Returns a copy of this state with updated fields.
  ToyState copyWith({
    Offset? position,
    bool? isReacting,
    bool? isRaised,
    DateTime? reactionEndsAt,
    bool clearReactionEndsAt = false,
  }) {
    return ToyState(
      definition: definition,
      position: position ?? this.position,
      isReacting: isReacting ?? this.isReacting,
      isRaised: isRaised ?? this.isRaised,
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
    this.cooldownEndsAt,
    this.reactionEndsAt,
  });

  /// Static definition for this Hotspot.
  final HotspotDefinition definition;

  /// Whether the Hotspot is active and ready for pairing (not on cooldown).
  final bool isActive;

  /// Whether a transient visual reaction (e.g., hydrant bounce) is active.
  final bool isReacting;

  /// Timestamp when an inactive Hotspot resets back to [isActive].
  final DateTime? cooldownEndsAt;

  /// Timestamp when [isReacting] automatically clears.
  final DateTime? reactionEndsAt;

  /// Returns a copy of this state with updated fields.
  HotspotState copyWith({
    bool? isActive,
    bool? isReacting,
    DateTime? cooldownEndsAt,
    bool clearCooldownEndsAt = false,
    DateTime? reactionEndsAt,
    bool clearReactionEndsAt = false,
  }) {
    return HotspotState(
      definition: definition,
      isActive: isActive ?? this.isActive,
      isReacting: isReacting ?? this.isReacting,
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
    final hasTapBehavior = current.definition.tapSound != null ||
        current.definition.tapEffect != null ||
        current.definition.canRaise;
    if (!hasTapBehavior) return;

    final updated = current.copyWith(
      isReacting: current.definition.tapEffect != null ||
          current.definition.tapSound != null,
      isRaised: nextRaised,
      reactionEndsAt: now.add(current.definition.reactionDuration),
    );
    _toys[id] = updated;

    _playSound(current.definition.tapSound);
    if (current.definition.tapEffect != null) {
      _effectsController.add(
        WorldEffectEvent(
          type: current.definition.tapEffect!,
          position: current.position,
        ),
      );
    }

    if (nextRaised) {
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

    final sound = current.definition.tapSound;
    final effect = current.definition.tapEffect;
    if (sound == null && effect == null) return;

    final now = _clock.now();
    _hotspots[id] = current.copyWith(
      isReacting: true,
      reactionEndsAt: now.add(current.definition.reactionDuration),
    );
    _playSound(sound);
    if (effect != null) {
      _effectsController.add(
        WorldEffectEvent(
          type: effect,
          position: current.definition.position,
        ),
      );
    }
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

  void _playSound(SoundSpec? spec) {
    if (spec == null) return;
    _audio.play(spec.cue, intensity: spec.intensity);
  }

  void _checkPairings(ToyState toyState) {
    final now = _clock.now();
    final toyPosition = toyState.position;
    final raisedOffset = toyState.definition.raisedPairingOffset;
    final probePositions = [
      toyPosition,
      if (toyState.isRaised && raisedOffset != Offset.zero)
        toyPosition + raisedOffset,
    ];

    for (final rule in definition.pairings) {
      if (rule.toyId != toyState.definition.id) continue;
      final target = _hotspots[rule.hotspotId];
      if (target == null || !target.isActive) continue;

      final matches = probePositions.any(
        (probe) =>
            (probe - target.definition.position).distance <=
            target.definition.pairingRadius,
      );
      if (!matches) continue;

      final cooldown = target.definition.cooldownDuration;
      _hotspots[rule.hotspotId] = target.copyWith(
        isActive: cooldown == null,
        isReacting: true,
        cooldownEndsAt: cooldown == null ? null : now.add(cooldown),
        reactionEndsAt: now.add(target.definition.reactionDuration),
      );
      _playSound(rule.sound);

      for (final effect in rule.effects) {
        _effectsController.add(
          WorldEffectEvent(
            type: effect,
            position: toyPosition,
            targetPosition: target.definition.position,
          ),
        );
      }
    }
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
          clearReactionEndsAt: true,
        );
      }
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
