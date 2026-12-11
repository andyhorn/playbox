import 'dart:async';

import 'package:flame/components.dart';
import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:playbox/flame/padded_hitbox.dart';
import 'package:playbox/flame/rive_actor_slot.dart';
import 'package:playbox/flame/sprite_loader.dart';
import 'package:playbox/ports/rive_actor_port.dart';

enum _Mood { calm, excited }

const _testContract = RiveActorContract(
  assetPath: 'assets/rive/test.riv',
  artboard: 'Test',
  artboardSize: Size(260, 154),
  stateMachine: 'TestMachine',
  viewModel: 'Test Data',
  properties: [
    RivePropertySpec('isSleeping', RivePropertyType.boolean),
    RivePropertySpec('isReacting', RivePropertyType.boolean),
    RivePropertySpec('speed', RivePropertyType.number),
    RivePropertySpec('mood', RivePropertyType.string),
    RivePropertySpec('bounce', RivePropertyType.trigger),
  ],
);

class _TestFallback extends PositionComponent
    with HasGameReference<FlameGame>, SpriteLoader, BundledSprite {
  _TestFallback() : super(size: Vector2(260, 154));

  @override
  String get spriteAssetFile => 'fire_truck.png';
}

class _NeverMountedFallback extends _TestFallback {
  @override
  Future<void> get mounted => Completer<void>().future;
}

class _FakeRiveComponent extends PositionComponent {
  _FakeRiveComponent(this.log);

  final List<String> log;

  @override
  void onMount() {
    super.onMount();
    log.add('mount');
  }
}

class _FakeRiveActorBinding implements RiveActorBinding {
  _FakeRiveActorBinding(this.log);

  final List<String> log;
  bool throwOnWrite = false;
  bool throwOnFire = false;
  bool throwOnDispose = false;
  int disposeCount = 0;
  bool? componentMountedAtDispose;
  PositionComponent? component;

  void _record(String call) {
    if (throwOnWrite) {
      throw StateError('binding failed');
    }
    log.add(call);
  }

  @override
  void setBool(String name, bool value) => _record('bool:$name:$value');

  @override
  void setNumber(String name, double value) => _record('number:$name:$value');

  @override
  void setString(String name, String value) => _record('string:$name:$value');

  @override
  void fire(String trigger) {
    if (throwOnFire) {
      throw StateError('fire failed');
    }
    _record('fire:$trigger');
  }

  @override
  void apply() => _record('apply');

  @override
  void dispose() {
    disposeCount++;
    componentMountedAtDispose = component?.isMounted;
    log.add('dispose');
    if (throwOnDispose) {
      throw StateError('dispose failed');
    }
  }
}

class _FakeRiveActorPort implements RiveActorPort {
  _FakeRiveActorPort({this.result, this.error});

  final Completer<LoadedRiveActor?> _completer = Completer();
  final LoadedRiveActor? result;
  final Object? error;
  bool immediate = true;
  Future<void> _delivered = Future<void>.value();

  Future<void> get delivered => _delivered;

  @override
  Future<LoadedRiveActor?> load(RiveActorContract contract) {
    if (error != null) {
      return Future.error(error!);
    }
    if (immediate) {
      return Future.value(result);
    }
    return _completer.future;
  }

  void complete() {
    _completer.complete(result);
    _delivered = _completer.future.then((_) {});
  }
}

class _Rig {
  _Rig({
    required this.game,
    required this.slot,
    required this.fallback,
    required this.binding,
    required this.component,
    required this.port,
    required this.log,
  });

  final FlameGame game;
  final RiveActorSlot<_TestFallback> slot;
  final _TestFallback fallback;
  final _FakeRiveActorBinding binding;
  final _FakeRiveComponent component;
  final _FakeRiveActorPort port;
  final List<String> log;
}

_Rig _buildRig({
  List<RiveSync> Function()? syncs,
  bool deferLoad = false,
  bool nullResult = false,
  Object? error,
  _TestFallback? fallback,
  Future<void> Function()? prepareFallback,
}) {
  final log = <String>[];
  final binding = _FakeRiveActorBinding(log);
  final component = _FakeRiveComponent(log);
  binding.component = component;
  final port = _FakeRiveActorPort(
    result: nullResult ? null : LoadedRiveActor(component, binding),
    error: error,
  )..immediate = !deferLoad;
  final slotFallback = fallback ?? _TestFallback();
  final slot = RiveActorSlot<_TestFallback>(
    port: port,
    contract: _testContract,
    fallback: slotFallback,
    syncs: syncs?.call() ?? const [],
    position: Vector2(400, 300),
    size: Vector2(260, 154),
    prepareFallback: prepareFallback ?? slotFallback.ensureSpriteLoaded,
  );
  return _Rig(
    game: FlameGame(),
    slot: slot,
    fallback: slotFallback,
    binding: binding,
    component: component,
    port: port,
    log: log,
  );
}

Future<void> _mount(WidgetTester tester, _Rig rig) async {
  await tester.pumpWidget(
    MaterialApp(home: GameWidget<FlameGame>(game: rig.game)),
  );
  await tester.pump();
  await tester.runAsync(() async {
    await rig.game.world.add(rig.slot);
    await rig.game.ready();
  });
  await _settle(tester, rig);
}

Future<void> _awaitLoad(WidgetTester tester, _Rig rig) async {
  await tester.runAsync(() async {
    await rig.port.delivered;
    await rig.fallback.ensureSpriteLoaded();
    await pumpEventQueue();
  });
}

Future<void> _settle(WidgetTester tester, _Rig rig) async {
  await _awaitLoad(tester, rig);
  await tester.pump();
  for (var i = 0; i < 3; i++) {
    rig.game.update(0.016);
  }
}

void main() {
  testWidgets('shows the fallback when the port has no file', (tester) async {
    final rig = _buildRig(nullResult: true);
    await _mount(tester, rig);

    expect(rig.slot.isShowingRive, isFalse);
    expect(rig.fallback.isMounted, isTrue);
    expect(rig.fallback.hasSprite, isTrue);
    expect(rig.component.isMounted, isFalse);
    expect(rig.fallback.position, equals(Vector2(130, 77)));
    expect(rig.fallback.anchor, equals(Anchor.center));
  });

  testWidgets('shows the fallback when the port throws', (tester) async {
    final rig = _buildRig(error: StateError('boom'));
    await _mount(tester, rig);

    expect(rig.slot.isShowingRive, isFalse);
    expect(rig.fallback.isMounted, isTrue);
    expect(rig.component.isMounted, isFalse);
  });

  testWidgets(
    'shows the fallback until the load completes, then swaps to the Rive component',
    (tester) async {
      final rig = _buildRig(deferLoad: true);
      await _mount(tester, rig);

      expect(rig.slot.isShowingRive, isFalse);
      expect(rig.fallback.isMounted, isTrue);
      expect(rig.component.isMounted, isFalse);

      rig.port.complete();
      await _settle(tester, rig);

      expect(rig.slot.isShowingRive, isTrue);
      expect(rig.fallback.isMounted, isFalse);
      expect(rig.component.isMounted, isTrue);
      expect(rig.component.parent, same(rig.slot));
    },
  );

  testWidgets('Rive component fills the slot at the same size', (tester) async {
    final rig = _buildRig();
    await _mount(tester, rig);

    expect(rig.component.isMounted, isTrue);
    expect(rig.component.size, equals(rig.slot.size));
    expect(rig.component.position, equals(Vector2.zero()));
    expect(rig.component.anchor, equals(Anchor.topLeft));
  });

  testWidgets(
    'pushes bool, number and enum syncs to the binding only when they change',
    (tester) async {
      var sleeping = false;
      var speed = 1.0;
      var mood = _Mood.calm;
      final rig = _buildRig(
        syncs: () => [
          RiveBoolSync('isSleeping', () => sleeping),
          RiveNumberSync('speed', () => speed),
          RiveEnumSync<_Mood>('mood', () => mood),
        ],
      );
      await _mount(tester, rig);

      expect(
        rig.log.where((c) => c.contains(':')).toList(),
        equals([
          'bool:isSleeping:false',
          'number:speed:1.0',
          'string:mood:calm',
        ]),
      );

      rig.log.clear();
      rig.game.update(0.016);
      rig.game.update(0.016);
      expect(rig.log, isEmpty);

      sleeping = true;
      rig.game.update(0.016);
      expect(rig.log, equals(['bool:isSleeping:true']));

      rig.log.clear();
      speed = 2.5;
      mood = _Mood.excited;
      rig.game.update(0.016);
      expect(rig.log, equals(['number:speed:2.5', 'string:mood:excited']));

      rig.log.clear();
      rig.game.update(0.016);
      expect(rig.log, isEmpty);
    },
  );

  testWidgets(
    'rising trigger fires once per false-to-true change and not on the first frame',
    (tester) async {
      var level = true;
      final rig = _buildRig(
        syncs: () => [RiveRisingTriggerSync('bounce', () => level)],
      );
      await _mount(tester, rig);

      rig.game.update(0.016);
      rig.game.update(0.016);
      expect(rig.log.where((c) => c.startsWith('fire')), isEmpty);

      level = false;
      rig.game.update(0.016);
      expect(rig.log.where((c) => c.startsWith('fire')), isEmpty);

      level = true;
      rig.game.update(0.016);
      rig.game.update(0.016);
      expect(rig.log.where((c) => c == 'fire:bounce'), hasLength(1));

      level = false;
      rig.game.update(0.016);
      level = true;
      rig.game.update(0.016);
      expect(rig.log.where((c) => c == 'fire:bounce'), hasLength(2));
    },
  );

  testWidgets(
    'fireTrigger uses the binding in Rive mode and orElse in fallback mode',
    (tester) async {
      final fallbackRig = _buildRig(nullResult: true);
      await _mount(tester, fallbackRig);
      _TestFallback? received;
      fallbackRig.slot.fireTrigger('bounce', orElse: (f) => received = f);
      expect(received, same(fallbackRig.fallback));
      expect(fallbackRig.log, isNot(contains('fire:bounce')));

      final riveRig = _buildRig();
      await _mount(tester, riveRig);
      var orElseCalled = false;
      riveRig.slot.fireTrigger('bounce', orElse: (_) => orElseCalled = true);
      expect(riveRig.log, contains('fire:bounce'));
      expect(orElseCalled, isFalse);
    },
  );

  testWidgets('disposes a load that finishes after the slot was disposed', (
    tester,
  ) async {
    final rig = _buildRig(deferLoad: true);
    await _mount(tester, rig);

    rig.slot.dispose();
    rig.port.complete();
    await _settle(tester, rig);

    expect(rig.binding.disposeCount, equals(1));
    expect(rig.component.isMounted, isFalse);
    expect(rig.slot.isShowingRive, isFalse);
  });

  testWidgets('disposes the binding when the slot is removed', (tester) async {
    final rig = _buildRig();
    await _mount(tester, rig);
    expect(rig.binding.disposeCount, equals(0));

    rig.slot.removeFromParent();
    rig.game.update(0.016);
    rig.game.update(0.016);
    expect(rig.binding.disposeCount, equals(1));

    rig.slot.dispose();
    expect(rig.binding.disposeCount, equals(1));
    expect(rig.slot.isShowingRive, isFalse);
  });

  testWidgets(
    'disposes an arrived actor when the slot is disposed before the fallback mounts',
    (tester) async {
      final rig = _buildRig(fallback: _NeverMountedFallback());
      await _mount(tester, rig);
      expect(rig.slot.isShowingRive, isFalse);
      expect(rig.binding.disposeCount, equals(0));

      rig.slot.dispose();

      expect(rig.binding.disposeCount, equals(1));
      expect(rig.component.isMounted, isFalse);
      expect(rig.slot.isShowingRive, isFalse);
    },
  );

  testWidgets('reverts when the binding throws while priming', (tester) async {
    final rig = _buildRig(
      syncs: () => [RiveBoolSync('isSleeping', () => true)],
    );
    rig.binding.throwOnWrite = true;
    await _mount(tester, rig);

    expect(rig.slot.isShowingRive, isFalse);
    expect(rig.fallback.isMounted, isTrue);
    expect(rig.component.isMounted, isFalse);
    expect(rig.log, isNot(contains('mount')));
    expect(rig.binding.disposeCount, equals(1));

    rig.game.update(0.016);
    expect(rig.binding.disposeCount, equals(1));
  });

  testWidgets('fireTrigger reverts and calls orElse when fire throws', (
    tester,
  ) async {
    final rig = _buildRig();
    await _mount(tester, rig);
    expect(rig.slot.isShowingRive, isTrue);

    rig.binding.throwOnFire = true;
    _TestFallback? received;
    rig.slot.fireTrigger('bounce', orElse: (f) => received = f);
    rig.game.update(0.016);
    rig.game.update(0.016);

    expect(received, same(rig.fallback));
    expect(rig.slot.isShowingRive, isFalse);
    expect(rig.fallback.isMounted, isTrue);
    expect(rig.component.isMounted, isFalse);
    expect(rig.binding.disposeCount, equals(1));
  });

  testWidgets('still swaps to Rive when prepareFallback throws', (
    tester,
  ) async {
    final rig = _buildRig(prepareFallback: () async => throw StateError('no'));
    await _mount(tester, rig);

    expect(rig.slot.isShowingRive, isTrue);
    expect(rig.component.isMounted, isTrue);
    expect(rig.fallback.isMounted, isFalse);
  });

  testWidgets(
    'pushes and applies the current state before adding the Rive component',
    (tester) async {
      final rig = _buildRig(
        syncs: () => [
          RiveBoolSync('isSleeping', () => true),
          RiveBoolSync('isReacting', () => false),
        ],
      );
      await _mount(tester, rig);

      expect(
        rig.log,
        equals([
          'bool:isSleeping:true',
          'bool:isReacting:false',
          'apply',
          'mount',
        ]),
      );
    },
  );

  testWidgets('reverts to the fallback when the binding throws', (
    tester,
  ) async {
    var sleeping = false;
    final rig = _buildRig(
      syncs: () => [RiveBoolSync('isSleeping', () => sleeping)],
    );
    await _mount(tester, rig);
    expect(rig.slot.isShowingRive, isTrue);
    expect(rig.fallback.isMounted, isFalse);

    rig.binding.throwOnWrite = true;
    sleeping = true;
    rig.game.update(0.016);
    rig.game.update(0.016);
    rig.game.update(0.016);

    expect(rig.slot.isShowingRive, isFalse);
    expect(rig.component.isMounted, isFalse);
    expect(rig.fallback.isMounted, isTrue);
    expect(rig.fallback.hasSprite, isTrue);
    expect(rig.binding.disposeCount, equals(1));
    expect(rig.binding.componentMountedAtDispose, isFalse);

    rig.binding.throwOnWrite = false;
    rig.log.clear();
    sleeping = false;
    rig.game.update(0.016);
    expect(rig.log, isEmpty);
    expect(rig.slot.isShowingRive, isFalse);
  });

  testWidgets(
    'shows the fallback when fire throws in the same frame as the swap',
    (tester) async {
      final rig = _buildRig(deferLoad: true);
      await _mount(tester, rig);
      rig.port.complete();
      await _awaitLoad(tester, rig);
      expect(rig.slot.isShowingRive, isTrue);
      expect(rig.fallback.isMounted, isTrue);
      expect(rig.fallback.isRemoving, isTrue);

      rig.binding.throwOnFire = true;
      _TestFallback? received;
      rig.slot.fireTrigger('bounce', orElse: (f) => received = f);
      rig.game.update(0.016);
      rig.game.update(0.016);

      expect(received, same(rig.fallback));
      expect(rig.slot.isShowingRive, isFalse);
      expect(rig.fallback.isMounted, isTrue);
      expect(rig.fallback.isRemoving, isFalse);
      expect(rig.component.isMounted, isFalse);
      expect(rig.binding.disposeCount, equals(1));
    },
  );

  testWidgets('dispose survives a binding whose dispose throws', (
    tester,
  ) async {
    final rig = _buildRig();
    await _mount(tester, rig);
    rig.binding.throwOnDispose = true;

    expect(rig.slot.dispose, returnsNormally);
    rig.game.update(0.016);

    expect(rig.binding.disposeCount, equals(1));
    expect(rig.slot.isShowingRive, isFalse);
    expect(rig.component.isMounted, isFalse);

    rig.slot.dispose();
    expect(rig.binding.disposeCount, equals(1));
  });

  testWidgets('reverts to the fallback when the binding cannot dispose', (
    tester,
  ) async {
    final rig = _buildRig(
      syncs: () => [RiveBoolSync('isSleeping', () => true)],
    );
    rig.binding
      ..throwOnWrite = true
      ..throwOnDispose = true;
    await _mount(tester, rig);

    expect(rig.slot.isShowingRive, isFalse);
    expect(rig.fallback.isMounted, isTrue);
    expect(rig.binding.disposeCount, equals(1));
  });

  test('NoRiveActorPort never loads a file', () async {
    expect(await const NoRiveActorPort().load(_testContract), isNull);
  });
}
