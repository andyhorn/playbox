import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:playbox/ports/settings_store.dart';
import 'package:playbox/worlds/world_definition.dart';

/// Pure Dart controller for an active World's simulation state and viewport bounds.
class WorldController extends ChangeNotifier {
  WorldController({
    required this.definition,
    required this.settings,
  });

  final WorldDefinition definition;
  final SettingsStore settings;

  /// Fixed virtual landscape viewport size for the World canvas.
  Size get viewportSize =>
      Size(definition.virtualWidth, definition.virtualHeight);

  /// Virtual coordinate bounds `(0, 0, virtualWidth, virtualHeight)`.
  Rect get bounds =>
      Rect.fromLTWH(0, 0, definition.virtualWidth, definition.virtualHeight);
}
