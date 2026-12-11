import 'dart:async';

import 'package:flame/components.dart';
import 'package:flutter/foundation.dart' show debugPrint;
import 'package:playbox/flame/rive_slot_owner.dart';
import 'package:playbox/ports/rive_actor_port.dart';

/// A state value pushed to the bound view model every update.
sealed class RiveSync {
  /// Creates a sync that writes to the property [name].
  const RiveSync(this.name);

  /// The view-model property this sync writes.
  final String name;
}

/// Pushes a boolean into a boolean property.
class RiveBoolSync extends RiveSync {
  /// Creates a boolean sync for [name].
  const RiveBoolSync(super.name, this.read);

  /// Reads the current value.
  final bool Function() read;
}

/// Pushes a number into a number property.
class RiveNumberSync extends RiveSync {
  /// Creates a number sync for [name].
  const RiveNumberSync(super.name, this.read);

  /// Reads the current value.
  final double Function() read;
}

/// Pushes a Dart enum as its `.name` into a string property (OpenRive has no
/// enum properties).
class RiveEnumSync<E extends Enum> extends RiveSync {
  /// Creates an enum sync for [name].
  const RiveEnumSync(super.name, this.read);

  /// Reads the current value.
  final E Function() read;
}

/// Fires the trigger [name] once on each false-to-true change of [read].
class RiveRisingTriggerSync extends RiveSync {
  /// Creates a rising-edge trigger sync for [name].
  const RiveRisingTriggerSync(super.name, this.read);

  /// Reads the current level.
  final bool Function() read;
}

/// Shows an Actor from a Rive file when the port loads one, and [fallback]
/// otherwise.
class RiveActorSlot<T extends PositionComponent> extends PositionComponent
    with HasVisibility {
  /// Creates a slot that shows [fallback] first and swaps to the Rive file
  /// described by [contract] once [port] loads it.
  ///
  /// [prepareFallback] runs in parallel with the load, so the fallback is
  /// ready to be shown again if the Rive file later fails.
  RiveActorSlot({
    required this.port,
    required this.contract,
    required this.fallback,
    required this.syncs,
    required super.position,
    required super.size,
    this.prepareFallback,
  }) : super(anchor: Anchor.center) {
    assert(_syncsMatchContract(), 'syncs must match the contract properties');
    fallback
      ..anchor = Anchor.center
      ..position = size / 2;
    add(fallback);
  }

  /// Supplies the Rive file.
  final RiveActorPort port;

  /// What the Rive file must contain.
  final RiveActorContract contract;

  /// The component shown until, or instead of, the Rive Actor.
  final T fallback;

  /// Optional warm-up for [fallback], run alongside the Rive load.
  final Future<void> Function()? prepareFallback;

  /// State pushed to the Rive file's view model.
  final List<RiveSync> syncs;

  final Map<RiveSync, Object> _lastPushed = {};

  RiveActorBinding? _binding;
  PositionComponent? _riveComponent;
  LoadedRiveActor? _arrived;
  bool _disposed = false;
  bool _reverted = false;

  bool _syncsMatchContract() {
    final types = {for (final p in contract.properties) p.name: p.type};
    for (final sync in syncs) {
      final expected = switch (sync) {
        RiveBoolSync() => RivePropertyType.boolean,
        RiveNumberSync() => RivePropertyType.number,
        RiveEnumSync() => RivePropertyType.string,
        RiveRisingTriggerSync() => RivePropertyType.trigger,
      };
      if (types[sync.name] != expected) {
        throw AssertionError(
          'Sync "${sync.name}" needs a ${expected.name} property in '
          '${contract.assetPath}, found ${types[sync.name]?.name}.',
        );
      }
    }
    return true;
  }

  /// Whether the Rive Actor, rather than the fallback, is being shown.
  bool get isShowingRive => _riveComponent != null && !_reverted && !_disposed;

  @override
  Future<void> onLoad() async {
    await super.onLoad();
    final game = findGame();
    if (game is RiveSlotOwner) {
      game.registerSlot(this);
    }
    unawaited(_load());
  }

  Future<void> _load() async {
    final results = await Future.wait<Object?>([
      _loadActor(),
      _prepareFallback(),
    ]);
    final actor = results.first as LoadedRiveActor?;
    if (actor == null) {
      return;
    }
    if (_disposed) {
      _disposeQuietly(actor.binding);
      return;
    }
    _arrived = actor;
    await fallback.mounted;
    final arrived = _arrived;
    _arrived = null;
    if (arrived != null) {
      _swapToRive(arrived);
    }
  }

  Future<LoadedRiveActor?> _loadActor() async {
    try {
      return await port.load(contract);
    } on Object catch (error) {
      debugPrint('[rive] ${contract.assetPath}: load threw ($error).');
      return null;
    }
  }

  Future<void> _prepareFallback() async {
    try {
      await prepareFallback?.call();
    } on Object {
      return;
    }
  }

  void _swapToRive(LoadedRiveActor actor) {
    final binding = actor.binding;
    _binding = binding;
    final primed = _guard(() {
      _pushSyncs(binding);
      binding.apply();
    });
    if (!primed) {
      _disposeBinding();
      return;
    }
    final component = actor.component
      ..anchor = Anchor.topLeft
      ..position = Vector2.zero()
      ..size = size.clone();
    _riveComponent = component;
    fallback.removeFromParent();
    add(component);
    debugPrint('[rive] ${contract.assetPath}: showing Rive.');
  }

  /// In Rive mode fires [trigger]; otherwise, including after [dispose], calls
  /// [orElse] with [fallback].
  void fireTrigger(String trigger, {void Function(T fallback)? orElse}) {
    assert(
      contract.properties.any(
        (p) => p.name == trigger && p.type == RivePropertyType.trigger,
      ),
      'Trigger "$trigger" is not a trigger property of ${contract.assetPath}.',
    );
    final binding = _binding;
    if (isShowingRive &&
        binding != null &&
        _guard(() => binding.fire(trigger))) {
      return;
    }
    orElse?.call(fallback);
  }

  @override
  void update(double dt) {
    super.update(dt);
    if (_disposed) {
      return;
    }
    if (_reverted) {
      _disposeBindingOnceUnmounted();
      return;
    }
    final binding = _binding;
    if (isShowingRive && binding != null) {
      _guard(() => _pushSyncs(binding));
    }
  }

  void _pushSyncs(RiveActorBinding binding) {
    for (final sync in syncs) {
      switch (sync) {
        case RiveBoolSync():
          _pushIfChanged(
            sync,
            sync.read(),
            (v) => binding.setBool(sync.name, v),
          );
        case RiveNumberSync():
          _pushIfChanged(
            sync,
            sync.read(),
            (v) => binding.setNumber(sync.name, v),
          );
        case RiveEnumSync():
          _pushIfChanged(
            sync,
            sync.read().name,
            (v) => binding.setString(sync.name, v),
          );
        case RiveRisingTriggerSync():
          final level = sync.read();
          final wasHigh = _lastPushed[sync] as bool? ?? level;
          _lastPushed[sync] = level;
          if (level && !wasHigh) {
            binding.fire(sync.name);
          }
      }
    }
  }

  void _pushIfChanged<V extends Object>(
    RiveSync sync,
    V value,
    void Function(V value) write,
  ) {
    if (_lastPushed[sync] == value) {
      return;
    }
    write(value);
    _lastPushed[sync] = value;
  }

  bool _guard(void Function() action) {
    try {
      action();
      return true;
    } on Object catch (error) {
      debugPrint(
        '[rive] ${contract.assetPath}: reverted to fallback ($error).',
      );
      _revertToFallback();
      return false;
    }
  }

  void _revertToFallback() {
    if (_reverted) {
      return;
    }
    _reverted = true;
    _riveComponent?.removeFromParent();
    if (!fallback.isMounted || fallback.isRemoving) {
      add(fallback);
    }
  }

  // The native artboard must outlive the last frame the component can render.
  void _disposeBindingOnceUnmounted() {
    final component = _riveComponent;
    if (_binding == null || (component != null && component.isMounted)) {
      return;
    }
    _disposeBinding();
  }

  void _disposeBinding() {
    final binding = _binding;
    _binding = null;
    if (binding != null) {
      _disposeQuietly(binding);
    }
  }

  void _disposeQuietly(RiveActorBinding binding) {
    try {
      binding.dispose();
    } on Object {
      return;
    }
  }

  /// Releases native resources immediately; idempotent. A load that finishes
  /// afterwards is disposed on arrival.
  ///
  /// The native objects are freed at once, so call this only when the slot can
  /// no longer render. Games get this for free by mixing in [RiveSlotOwner],
  /// because Flame does not call onRemove on a game's descendants when its
  /// GameWidget is disposed.
  void dispose() {
    if (_disposed) {
      return;
    }
    _disposed = true;
    _riveComponent?.removeFromParent();
    final arrived = _arrived;
    _arrived = null;
    if (arrived != null) {
      _disposeQuietly(arrived.binding);
    }
    _disposeBinding();
  }

  @override
  void onRemove() {
    final game = findGame();
    if (game is RiveSlotOwner) {
      game.unregisterSlot(this);
    }
    dispose();
    super.onRemove();
  }
}
