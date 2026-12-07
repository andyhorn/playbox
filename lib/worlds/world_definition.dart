import 'dart:ui';

import 'package:playbox/ports/audio_port.dart';

/// Canonical identifiers for Playbox Worlds.
enum WorldId {
  fireStation,
  digSite,
}

/// Declarative definition for a themed Playbox World.
class WorldDefinition {
  /// Creates metadata and palette settings for a themed Playbox World.
  const WorldDefinition({
    required this.id,
    required this.accessibilityLabel,
    required this.entrySound,
    required this.entrySoundIntensity,
    required this.primaryColor,
    required this.accentColor,
    required this.skyColor,
    required this.groundColor,
    this.virtualWidth = 1366,
    this.virtualHeight = 1024,
  });

  final WorldId id;
  final String accessibilityLabel;
  final SoundCue entrySound;
  final SoundIntensity entrySoundIntensity;
  final Color primaryColor;
  final Color accentColor;
  final Color skyColor;
  final Color groundColor;
  final double virtualWidth;
  final double virtualHeight;
}

/// Built-in World definitions shown on the Home Hub.
abstract final class WorldRegistry {
  static const List<WorldDefinition> v1Worlds = [
    WorldDefinition(
      id: WorldId.fireStation,
      accessibilityLabel: 'Fire Station',
      entrySound: SoundCue.fireStationEntry,
      entrySoundIntensity: SoundIntensity.loudAlert,
      primaryColor: Color(0xFFE53935),
      accentColor: Color(0xFFFFB300),
      skyColor: Color(0xFF90CAF9),
      groundColor: Color(0xFF8D99AE),
    ),
    WorldDefinition(
      id: WorldId.digSite,
      accessibilityLabel: 'Dig Site',
      entrySound: SoundCue.digSiteEntry,
      entrySoundIntensity: SoundIntensity.standard,
      primaryColor: Color(0xFFF9A825),
      accentColor: Color(0xFF5D4037),
      skyColor: Color(0xFFB3E5FC),
      groundColor: Color(0xFFD7A86E),
    ),
  ];

  /// Returns the [WorldDefinition] matching [id].
  static WorldDefinition byId(WorldId id) {
    return v1Worlds.firstWhere((world) => world.id == id);
  }
}
