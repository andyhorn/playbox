import 'package:flame/components.dart';
import 'package:flame/game.dart';
import 'package:playbox/flame/rive_actor_slot.dart';

/// Disposes every [RiveActorSlot] in a game when the game is removed.
///
/// Flame does not call onRemove on a game's descendants when its GameWidget is
/// disposed, so slots rely on this mixin to release their native resources.
mixin RiveSlotOwner on FlameGame {
  final Set<RiveActorSlot<PositionComponent>> _slots = {};

  /// Tracks [slot] so it is disposed with the game.
  ///
  /// Called by [RiveActorSlot.onLoad]; games don't call it.
  void registerSlot(RiveActorSlot<PositionComponent> slot) => _slots.add(slot);

  /// Stops tracking [slot].
  ///
  /// Called by [RiveActorSlot.onRemove]; games don't call it.
  void unregisterSlot(RiveActorSlot<PositionComponent> slot) =>
      _slots.remove(slot);

  @override
  void onRemove() {
    for (final slot in _slots.toList()) {
      slot.dispose();
    }
    super.onRemove();
  }
}
