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
      RivePropertySpec('isReacting', RivePropertyType.boolean),
      RivePropertySpec('bounce', RivePropertyType.trigger),
    ],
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
}
