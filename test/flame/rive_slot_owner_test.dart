import 'dart:async';

import 'package:flame/components.dart';
import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:playbox/flame/rive_actor_slot.dart';
import 'package:playbox/flame/rive_slot_owner.dart';
import 'package:playbox/ports/rive_actor_port.dart';

const _contract = RiveActorContract(
  assetPath: 'assets/rive/test.riv',
  artboard: 'Test',
  artboardSize: Size(100, 100),
  stateMachine: 'TestMachine',
  viewModel: 'Test Data',
  properties: [],
);

class _OwnerGame extends FlameGame with RiveSlotOwner {
  final List<RiveActorSlot<PositionComponent>> unregistered = [];

  @override
  void unregisterSlot(RiveActorSlot<PositionComponent> slot) {
    unregistered.add(slot);
    super.unregisterSlot(slot);
  }
}

class _Binding implements RiveActorBinding {
  int disposeCount = 0;

  @override
  void setBool(String name, bool value) {}

  @override
  void setNumber(String name, double value) {}

  @override
  void setString(String name, String value) {}

  @override
  void fire(String trigger) {}

  @override
  void apply() {}

  @override
  void dispose() => disposeCount++;
}

class _Port implements RiveActorPort {
  _Port({this.deferred = false});

  final bool deferred;
  final binding = _Binding();
  final Completer<LoadedRiveActor?> _completer = Completer();

  LoadedRiveActor get _actor => LoadedRiveActor(PositionComponent(), binding);

  @override
  Future<LoadedRiveActor?> load(RiveActorContract contract) =>
      deferred ? _completer.future : Future.value(_actor);

  void complete() => _completer.complete(_actor);
}

RiveActorSlot<PositionComponent> _slot(_Port port) {
  return RiveActorSlot<PositionComponent>(
    port: port,
    contract: _contract,
    fallback: PositionComponent(size: Vector2.all(100)),
    syncs: const [],
    position: Vector2.zero(),
    size: Vector2.all(100),
  );
}

Future<void> _mount(
  WidgetTester tester,
  FlameGame game,
  List<Component> components,
) async {
  await tester.pumpWidget(MaterialApp(home: GameWidget<FlameGame>(game: game)));
  await tester.pump();
  await tester.runAsync(() async {
    await game.world.addAll(components);
    await game.ready();
  });
}

Future<void> _settle(WidgetTester tester, FlameGame game) async {
  await tester.runAsync(pumpEventQueue);
  await tester.pump();
  game.update(0.016);
  game.update(0.016);
}

void main() {
  testWidgets('disposes every slot, nested or not, when the game is removed', (
    tester,
  ) async {
    final game = _OwnerGame();
    final topPort = _Port();
    final nestedPort = _Port();
    final holder = PositionComponent()..add(_slot(nestedPort));
    await _mount(tester, game, [_slot(topPort), holder]);
    await _settle(tester, game);
    expect(topPort.binding.disposeCount, equals(0));
    expect(nestedPort.binding.disposeCount, equals(0));

    await tester.pumpWidget(const SizedBox());

    expect(topPort.binding.disposeCount, equals(1));
    expect(nestedPort.binding.disposeCount, equals(1));
  });

  testWidgets('disposes a binding that arrives after the game was removed', (
    tester,
  ) async {
    final game = _OwnerGame();
    final port = _Port(deferred: true);
    await _mount(tester, game, [_slot(port)]);
    await _settle(tester, game);

    await tester.pumpWidget(const SizedBox());
    expect(port.binding.disposeCount, equals(0));

    port.complete();
    await _settle(tester, game);

    expect(port.binding.disposeCount, equals(1));
  });

  testWidgets('a slot removed before its game unregisters from the owner', (
    tester,
  ) async {
    final game = _OwnerGame();
    final port = _Port();
    final slot = _slot(port);
    await _mount(tester, game, [slot]);
    await _settle(tester, game);

    slot.removeFromParent();
    await _settle(tester, game);
    expect(game.unregistered, equals([slot]));
    expect(port.binding.disposeCount, equals(1));

    await tester.pumpWidget(const SizedBox());
    expect(port.binding.disposeCount, equals(1));
  });

  testWidgets('a slot in a plain game loads and swaps to Rive', (tester) async {
    final game = FlameGame();
    final slot = _slot(_Port());
    await _mount(tester, game, [slot]);
    await _settle(tester, game);

    expect(slot.isShowingRive, isTrue);
    expect(slot.fallback.isMounted, isFalse);
  });
}
