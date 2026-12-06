import 'dart:ui';

import 'package:playbox/ports/audio_port.dart';
import 'package:playbox/worlds/sandbox_definition.dart';

/// Canonical identifiers for Playbox v1 Worlds.
enum WorldId {
  fireStation,
  digSite,
}

/// Declarative definition for a themed Playbox World.
class WorldDefinition {
  const WorldDefinition({
    required this.id,
    required this.accessibilityLabel,
    required this.entrySound,
    required this.entrySoundIntensity,
    required this.primaryColor,
    required this.accentColor,
    required this.skyColor,
    required this.groundColor,
    this.toys = const [],
    this.hotspots = const [],
    this.pairings = const [],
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
  final List<ToyDefinition> toys;
  final List<HotspotDefinition> hotspots;
  final List<PairingRule> pairings;
  final double virtualWidth;
  final double virtualHeight;
}

/// Built-in v1 World definitions shown on the Home Hub.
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
      toys: [
        ToyDefinition(
          id: ToyId.fireTruck,
          initialPosition: Offset(320, 790),
          size: Size(220, 130),
          tapSound: SoundSpec(
            cue: SoundCue.fireTruckSiren,
            intensity: SoundIntensity.loudAlert,
          ),
          tapEffect: WorldEffectType.fireTruckLights,
          reactionDuration: Duration(seconds: 2),
        ),
        ToyDefinition(
          id: ToyId.waterHose,
          initialPosition: Offset(560, 840),
          size: Size(130, 96),
          reactionDuration: Duration(milliseconds: 800),
        ),
        ToyDefinition(
          id: ToyId.ladder,
          initialPosition: Offset(820, 740),
          size: Size(120, 210),
          canRaise: true,
          raisedPairingOffset: Offset(0, -140),
          reactionDuration: Duration(milliseconds: 800),
        ),
      ],
      hotspots: [
        HotspotDefinition(
          id: HotspotId.popupFlames,
          position: Offset(1010, 690),
          size: Size(150, 160),
          pairingRadius: 150,
          cooldownDuration: Duration(seconds: 4),
        ),
        HotspotDefinition(
          id: HotspotId.catInTree,
          position: Offset(1180, 420),
          size: Size(190, 260),
          pairingRadius: 170,
          cooldownDuration: Duration(seconds: 4),
        ),
        HotspotDefinition(
          id: HotspotId.fireHydrant,
          position: Offset(145, 735),
          size: Size(96, 130),
          tapSound: SoundSpec(cue: SoundCue.hydrantSplash),
          tapEffect: WorldEffectType.hydrantSplash,
        ),
      ],
      pairings: [
        PairingRule(
          toyId: ToyId.waterHose,
          hotspotId: HotspotId.popupFlames,
          sound: SoundSpec(cue: SoundCue.waterSpray),
          effects: [
            WorldEffectType.waterSpray,
            WorldEffectType.flamesExtinguished,
          ],
        ),
        PairingRule(
          toyId: ToyId.ladder,
          hotspotId: HotspotId.catInTree,
          sound: SoundSpec(cue: SoundCue.catMeow),
          effects: [WorldEffectType.catRescue],
        ),
      ],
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
