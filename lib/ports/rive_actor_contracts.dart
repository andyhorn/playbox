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
}
