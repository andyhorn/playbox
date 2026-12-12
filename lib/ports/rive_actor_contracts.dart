import 'dart:ui';

import 'package:playbox/ports/rive_actor_port.dart';

/// The Rive file contracts for every Actor; mirrors docs/rive-contracts.md.
abstract final class RiveActorContracts {
  /// The Fire Truck Actor.
  static const fireTruck = RiveActorContract(
    assetPath: 'assets/rive/fire_truck.riv',
    artboard: 'FireTruck',
    artboardSize: Size(260, 154),
    stateMachine: 'FireTruckMachine',
    viewModel: 'FireTruck Data',
    properties: [
      RivePropertySpec('isSleeping', RivePropertyType.boolean),
      RivePropertySpec('isSirenOn', RivePropertyType.boolean),
      RivePropertySpec('honk', RivePropertyType.trigger),
      RivePropertySpec('isDriving', RivePropertyType.boolean),
      RivePropertySpec('facingRight', RivePropertyType.boolean),
      RivePropertySpec('ladderLift', RivePropertyType.number),
      RivePropertySpec('dirt', RivePropertyType.number),
      RivePropertySpec('rider', RivePropertyType.string),
    ],
  );

  /// The artboard size every rescuee shares, which is also its display size
  /// in the Fire Station World.
  static const rescueeArtboardSize = Size(150, 190);

  /// The view-model properties every rescuee shares. `pose` is sent as a
  /// `RescueePose` value's name.
  static const rescueeProperties = [
    RivePropertySpec('isSleeping', RivePropertyType.boolean),
    RivePropertySpec('pose', RivePropertyType.string),
  ];

  /// The bear cub rescued from the house fire.
  static const bearCub = RiveActorContract(
    assetPath: 'assets/rive/bear_cub.riv',
    artboard: 'BearCub',
    artboardSize: rescueeArtboardSize,
    stateMachine: 'BearCubMachine',
    viewModel: 'BearCub Data',
    properties: rescueeProperties,
  );

  /// The kitten rescued from the cat tree.
  static const kitten = RiveActorContract(
    assetPath: 'assets/rive/kitten.riv',
    artboard: 'Kitten',
    artboardSize: rescueeArtboardSize,
    stateMachine: 'KittenMachine',
    viewModel: 'Kitten Data',
    properties: rescueeProperties,
  );

  /// Move & Go rear-facing runner Actor.
  static const moveRunner = RiveActorContract(
    assetPath: 'assets/rive/move_runner.riv',
    artboard: 'MoveRunner',
    artboardSize: Size(220, 260),
    stateMachine: 'MoveRunnerMachine',
    viewModel: 'MoveRunner Data',
    properties: [
      RivePropertySpec('isSleeping', RivePropertyType.boolean),
      RivePropertySpec('pose', RivePropertyType.string),
      RivePropertySpec('reactionProgress', RivePropertyType.number),
      RivePropertySpec('bounce', RivePropertyType.trigger),
    ],
  );

  /// The Dig Site Excavator Actor.
  static const excavator = RiveActorContract(
    assetPath: 'assets/rive/excavator.riv',
    artboard: 'Excavator',
    artboardSize: Size(220, 150),
    stateMachine: 'ExcavatorMachine',
    viewModel: 'Excavator Data',
    properties: [
      RivePropertySpec('isSleeping', RivePropertyType.boolean),
      RivePropertySpec('facingRight', RivePropertyType.boolean),
      RivePropertySpec('isDriving', RivePropertyType.boolean),
      RivePropertySpec('bounce', RivePropertyType.trigger),
      RivePropertySpec('scoop', RivePropertyType.trigger),
    ],
  );

  /// The Dig Site Dump Truck Actor.
  static const dumpTruck = RiveActorContract(
    assetPath: 'assets/rive/dump_truck.riv',
    artboard: 'DumpTruck',
    artboardSize: Size(230, 146),
    stateMachine: 'DumpTruckMachine',
    viewModel: 'DumpTruck Data',
    properties: [
      RivePropertySpec('isSleeping', RivePropertyType.boolean),
      RivePropertySpec('facingRight', RivePropertyType.boolean),
      RivePropertySpec('isDriving', RivePropertyType.boolean),
      RivePropertySpec('isLoaded', RivePropertyType.boolean),
      RivePropertySpec('isTipping', RivePropertyType.boolean),
      RivePropertySpec('bounce', RivePropertyType.trigger),
    ],
  );

  /// The Dig Site Crane Actor.
  static const crane = RiveActorContract(
    assetPath: 'assets/rive/crane.riv',
    artboard: 'Crane',
    artboardSize: Size(196, 276),
    stateMachine: 'CraneMachine',
    viewModel: 'Crane Data',
    properties: [
      RivePropertySpec('isSleeping', RivePropertyType.boolean),
      RivePropertySpec('facingRight', RivePropertyType.boolean),
      RivePropertySpec('isDriving', RivePropertyType.boolean),
      RivePropertySpec('stackHeight', RivePropertyType.number),
      RivePropertySpec('isReacting', RivePropertyType.boolean),
      RivePropertySpec('bounce', RivePropertyType.trigger),
    ],
  );

  /// The Airplane Sky Airplane Actor.
  static const airplane = RiveActorContract(
    assetPath: 'assets/rive/airplane.riv',
    artboard: 'Airplane',
    artboardSize: Size(216, 128),
    stateMachine: 'AirplaneMachine',
    viewModel: 'Airplane Data',
    properties: [
      RivePropertySpec('isSleeping', RivePropertyType.boolean),
      RivePropertySpec('pitch', RivePropertyType.number),
      RivePropertySpec('barrelRoll', RivePropertyType.trigger),
      RivePropertySpec('isCelebrating', RivePropertyType.boolean),
      RivePropertySpec('bounce', RivePropertyType.trigger),
    ],
  );
}
