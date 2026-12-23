import 'dart:ui';

import 'package:playbox/ports/audio_port.dart';

/// Canonical identifiers for Playbox Activities.
enum ActivityId {
  /// Coloring book Activity with magic inside-the-lines crayons.
  coloring,

  /// Letter Find Activity (A–Z letter names and phonics sounds).
  letterFind,

  /// Number Find Activity (1–5 / 1–10 numeral recognition).
  numberFind,

  /// Count Play Activity (1–5 / 1–10 drag-and-count play).
  countPlay,
}

/// Declarative definition for a Playbox Letters & Numbers Activity.
class ActivityDefinition {
  /// Creates metadata and storybook palette settings for an Activity.
  const ActivityDefinition({
    required this.id,
    required this.accessibilityLabel,
    this.entrySound = SoundCue.activityEntryChime,
    required this.primaryColor,
    required this.accentColor,
    required this.backdropColor,
    required this.groundColor,
    this.virtualWidth = 1366,
    this.virtualHeight = 1024,
  });

  /// Canonical Activity identifier.
  final ActivityId id;

  /// Screen-reader and test-harness accessibility label (never shown as visible text).
  final String accessibilityLabel;

  /// Signature audio cue played when entering this Activity outside Wind-Down.
  final SoundCue entrySound;

  /// Primary theme color for controls and Choice Tile borders.
  final Color primaryColor;

  /// Secondary highlight color for celebration accents.
  final Color accentColor;

  /// Daytime upper storybook backdrop color.
  final Color backdropColor;

  /// Daytime lower surface or ground color.
  final Color groundColor;

  /// Fixed Flame virtual landscape width in logical units.
  final double virtualWidth;

  /// Fixed Flame virtual landscape height in logical units.
  final double virtualHeight;
}

/// Built-in Playbox v2 Letters & Numbers Activity definitions.
abstract final class ActivityRegistry {
  /// Ordered list of built-in v2 Activities.
  static const List<ActivityDefinition> allActivities = [
    ActivityDefinition(
      id: ActivityId.coloring,
      accessibilityLabel: 'Coloring',
      entrySound: SoundCue.coloringEntry,
      primaryColor: Color(0xFFE54B3C),
      accentColor: Color(0xFFF6C93D),
      backdropColor: Color(0xFFFDEBD0),
      groundColor: Color(0xFFE6C99E),
    ),
    ActivityDefinition(
      id: ActivityId.letterFind,
      accessibilityLabel: 'Letter Find',
      primaryColor: Color(0xFF2E7D32),
      accentColor: Color(0xFFF59E0B),
      backdropColor: Color(0xFFF4F1E8),
      groundColor: Color(0xFFE3EAD8),
    ),
    ActivityDefinition(
      id: ActivityId.numberFind,
      accessibilityLabel: 'Number Find',
      primaryColor: Color(0xFF1565C0),
      accentColor: Color(0xFFFFB300),
      backdropColor: Color(0xFFF3F6FA),
      groundColor: Color(0xFFDBE8F4),
    ),
    ActivityDefinition(
      id: ActivityId.countPlay,
      accessibilityLabel: 'Count Play',
      primaryColor: Color(0xFFD97706),
      accentColor: Color(0xFF10B981),
      backdropColor: Color(0xFFFFF8EB),
      groundColor: Color(0xFFEBD9B7),
    ),
  ];

  /// Returns the [ActivityDefinition] matching [id].
  static ActivityDefinition byId(ActivityId id) {
    return allActivities.firstWhere((activity) => activity.id == id);
  }
}
