import 'dart:ui';

import 'package:playbox/ports/audio_port.dart';

/// Canonical identifiers for Playbox Worlds and Activities.
enum WorldId {
  /// Fire Station World.
  fireStation,

  /// Dig Site World.
  digSite,

  /// Airplane Sky World.
  airplaneSky,

  /// Ocean Reef World.
  oceanReef,

  /// Slime Lab World.
  slimeLab,

  /// Train Yard World.
  trainYard,

  /// Bug Garden World.
  bugGarden,

  /// Shape Sorter Activity.
  shapeSorter,

  /// Move & Go directional Activity.
  moveAndGo,

  /// Color Sort color-matching Activity.
  colorSort,
}

/// Declarative definition for a themed Playbox World or Activity.
class WorldDefinition {
  /// Creates metadata and palette settings for a Playbox destination.
  const WorldDefinition({
    required this.id,
    required this.accessibilityLabel,
    required this.entrySound,
    required this.entrySoundIntensity,
    required this.greetingVoice,
    required this.primaryColor,
    required this.accentColor,
    required this.skyColor,
    required this.groundColor,
    this.virtualWidth = 1366,
    this.virtualHeight = 1024,
  });

  /// Canonical destination identifier.
  final WorldId id;

  /// Screen-reader and test-harness accessibility label (never shown as visible text).
  final String accessibilityLabel;

  /// Signature audio cue played when entering this destination.
  final SoundCue entrySound;

  /// Intensity category used to route [entrySound] through Quiet Mode.
  final SoundIntensity entrySoundIntensity;

  /// Spoken greeting played after [entrySound]; silenced during Wind-Down.
  final SoundCue greetingVoice;

  /// Primary theme color for controls and accents.
  final Color primaryColor;

  /// Secondary highlight color for interactive feedback.
  final Color accentColor;

  /// Daytime sky or upper backdrop color.
  final Color skyColor;

  /// Daytime ground or lower surface color.
  final Color groundColor;

  /// Fixed Flame virtual landscape width in logical units.
  final double virtualWidth;

  /// Fixed Flame virtual landscape height in logical units.
  final double virtualHeight;
}

/// Built-in Playbox World and Activity definitions shown on the Home Hub.
abstract final class WorldRegistry {
  /// Ordered list of built-in destinations displayed on the Home Hub.
  static const List<WorldDefinition> allWorlds = [
    WorldDefinition(
      id: WorldId.fireStation,
      accessibilityLabel: 'Fire Station',
      entrySound: SoundCue.fireStationEntry,
      entrySoundIntensity: SoundIntensity.loudAlert,
      greetingVoice: SoundCue.voiceGreetingFireStation,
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
      greetingVoice: SoundCue.voiceGreetingDigSite,
      primaryColor: Color(0xFFF9A825),
      accentColor: Color(0xFF5D4037),
      skyColor: Color(0xFFB3E5FC),
      groundColor: Color(0xFFD7A86E),
    ),
    WorldDefinition(
      id: WorldId.airplaneSky,
      accessibilityLabel: 'Airplane Sky',
      entrySound: SoundCue.airplaneSkyEntry,
      entrySoundIntensity: SoundIntensity.standard,
      greetingVoice: SoundCue.voiceGreetingAirplaneSky,
      primaryColor: Color(0xFF1E88E5),
      accentColor: Color(0xFFFFCA28),
      skyColor: Color(0xFF81D4FA),
      groundColor: Color(0xFFE1F5FE),
    ),
    WorldDefinition(
      id: WorldId.oceanReef,
      accessibilityLabel: 'Ocean Reef',
      entrySound: SoundCue.oceanReefEntry,
      entrySoundIntensity: SoundIntensity.standard,
      greetingVoice: SoundCue.voiceGreetingOceanReef,
      primaryColor: Color(0xFF00897B),
      accentColor: Color(0xFFFFB74D),
      skyColor: Color(0xFF80DEEA),
      groundColor: Color(0xFFE6CFA3),
    ),
    WorldDefinition(
      id: WorldId.slimeLab,
      accessibilityLabel: 'Slime Lab',
      entrySound: SoundCue.slimeLabEntry,
      entrySoundIntensity: SoundIntensity.standard,
      greetingVoice: SoundCue.voiceGreetingSlimeLab,
      primaryColor: Color(0xFFAB47BC),
      accentColor: Color(0xFF4DD0E1),
      skyColor: Color(0xFFF3E5F5),
      groundColor: Color(0xFFE5C8A2),
    ),
    WorldDefinition(
      id: WorldId.trainYard,
      accessibilityLabel: 'Train Yard',
      entrySound: SoundCue.trainYardEntry,
      entrySoundIntensity: SoundIntensity.standard,
      greetingVoice: SoundCue.voiceGreetingTrainYard,
      primaryColor: Color(0xFFD84315),
      accentColor: Color(0xFFFBC02D),
      skyColor: Color(0xFFB3E5FC),
      groundColor: Color(0xFF9CCC65),
    ),
    WorldDefinition(
      id: WorldId.bugGarden,
      accessibilityLabel: 'Bug Garden',
      entrySound: SoundCue.bugGardenEntry,
      entrySoundIntensity: SoundIntensity.standard,
      greetingVoice: SoundCue.voiceGreetingBugGarden,
      primaryColor: Color(0xFFE53935),
      accentColor: Color(0xFF66BB6A),
      skyColor: Color(0xFFC8E6C9),
      groundColor: Color(0xFFAED581),
    ),
    WorldDefinition(
      id: WorldId.shapeSorter,
      accessibilityLabel: 'Shape Sorter',
      entrySound: SoundCue.shapeSorterEntry,
      entrySoundIntensity: SoundIntensity.standard,
      greetingVoice: SoundCue.voiceGreetingShapeSorter,
      primaryColor: Color(0xFF8E24AA),
      accentColor: Color(0xFFFF7043),
      skyColor: Color(0xFFFFE0B2),
      groundColor: Color(0xFFD7A86E),
    ),
    WorldDefinition(
      id: WorldId.moveAndGo,
      accessibilityLabel: 'Move & Go',
      entrySound: SoundCue.moveAndGoEntry,
      entrySoundIntensity: SoundIntensity.standard,
      greetingVoice: SoundCue.voiceGreetingMoveAndGo,
      primaryColor: Color(0xFF43A047),
      accentColor: Color(0xFFFF5252),
      skyColor: Color(0xFFA5D6A7),
      groundColor: Color(0xFF66BB6A),
    ),
    WorldDefinition(
      id: WorldId.colorSort,
      accessibilityLabel: 'Color Sort',
      entrySound: SoundCue.colorSortEntry,
      entrySoundIntensity: SoundIntensity.standard,
      greetingVoice: SoundCue.voiceGreetingColorSort,
      primaryColor: Color(0xFFE53935),
      accentColor: Color(0xFF1E88E5),
      skyColor: Color(0xFFFFE0B2),
      groundColor: Color(0xFFD7A86E),
    ),
  ];

  /// Returns the [WorldDefinition] matching [id].
  static WorldDefinition byId(WorldId id) {
    return allWorlds.firstWhere((world) => world.id == id);
  }
}
