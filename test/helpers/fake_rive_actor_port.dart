import 'package:flame/components.dart' show PositionComponent;
import 'package:playbox/ports/rive_actor_port.dart';

/// A binding that records every call, for tests that drive a Rive Actor.
class FakeRiveActorBinding implements RiveActorBinding {
  /// Creates a binding that was loaded for [contract].
  FakeRiveActorBinding(this.contract);

  /// The contract this binding was loaded for.
  final RiveActorContract contract;

  /// Every call made, such as `bool:isSleeping:true` or `fire:bounce`.
  final List<String> calls = [];

  /// How many times [dispose] was called.
  int disposeCount = 0;

  @override
  void setBool(String name, bool value) => calls.add('bool:$name:$value');

  @override
  void setNumber(String name, double value) => calls.add('number:$name:$value');

  @override
  void setString(String name, String value) => calls.add('string:$name:$value');

  @override
  void fire(String trigger) => calls.add('fire:$trigger');

  @override
  void apply() => calls.add('apply');

  @override
  void dispose() => disposeCount++;
}

/// A port that loads every contract, handing out a [FakeRiveActorBinding].
class FakeRiveActorPort implements RiveActorPort {
  /// Every binding handed out, in load order.
  final List<FakeRiveActorBinding> bindings = [];

  @override
  Future<LoadedRiveActor?> load(RiveActorContract contract) async {
    final binding = FakeRiveActorBinding(contract);
    bindings.add(binding);
    return LoadedRiveActor(PositionComponent(), binding);
  }
}
