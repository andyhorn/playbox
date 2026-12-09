import 'dart:ui';

import 'package:flame/components.dart';

/// The kind of a view-model property a Rive file must expose.
enum RivePropertyType {
  /// A true/false property.
  boolean,

  /// A numeric property.
  number,

  /// A text property; Dart enums are sent as their value name.
  string,

  /// A fire-once trigger property.
  trigger,
}

/// One view-model property a Rive file must expose.
class RivePropertySpec {
  /// Creates a spec for the property [name] of kind [type].
  const RivePropertySpec(this.name, this.type);

  /// The property name in the view model.
  final String name;

  /// The property's kind.
  final RivePropertyType type;
}

/// What an Actor's .riv must contain; mirrors docs/rive-contracts.md.
class RiveActorContract {
  /// Creates a contract for one Actor's Rive file.
  const RiveActorContract({
    required this.assetPath,
    required this.artboard,
    required this.artboardSize,
    required this.stateMachine,
    required this.viewModel,
    required this.properties,
  });

  /// Bundled asset path of the .riv file.
  final String assetPath;

  /// Artboard name inside the file.
  final String artboard;

  /// Size the artboard is authored at.
  final Size artboardSize;

  /// State machine name on the artboard.
  final String stateMachine;

  /// View model name bound to the artboard.
  final String viewModel;

  /// Every property the view model must expose, with its type.
  final List<RivePropertySpec> properties;

  /// The Fire Truck Actor.
  static const fireTruck = RiveActorContract(
    assetPath: 'assets/rive/fire_truck.riv',
    artboard: 'FireTruck',
    artboardSize: Size(260, 154),
    stateMachine: 'FireTruckMachine',
    viewModel: 'FireTruck Data',
    properties: [
      RivePropertySpec('isSleeping', RivePropertyType.boolean),
      RivePropertySpec('isReacting', RivePropertyType.boolean),
      RivePropertySpec('bounce', RivePropertyType.trigger),
    ],
  );
}

/// Writes values into a loaded Rive file's bound view model.
abstract interface class RiveActorBinding {
  /// Sets the boolean property [name].
  void setBool(String name, bool value);

  /// Sets the number property [name].
  void setNumber(String name, double value);

  /// Sets the string property [name].
  void setString(String name, String value);

  /// Fires the trigger property [trigger].
  void fire(String trigger);

  /// Applies pushed values now (the real port runs advanceAndApply(0)).
  void apply();

  /// Releases the native resources behind this binding.
  void dispose();
}

/// A loaded Rive Actor: the component to render and the binding to drive it.
class LoadedRiveActor {
  /// Pairs a renderable [component] with its [binding].
  const LoadedRiveActor(this.component, this.binding);

  /// The component that renders the Actor.
  final PositionComponent component;

  /// Writes state into the Actor.
  final RiveActorBinding binding;
}

/// Loads Rive Actors for the game.
abstract interface class RiveActorPort {
  /// Returns null when the file is absent, fails to load, or breaks [contract].
  Future<LoadedRiveActor?> load(RiveActorContract contract);
}

/// A port with no Rive files, so every slot shows its fallback.
class NoRiveActorPort implements RiveActorPort {
  /// Creates a port that never loads anything.
  const NoRiveActorPort();

  @override
  Future<LoadedRiveActor?> load(RiveActorContract contract) async => null;
}
