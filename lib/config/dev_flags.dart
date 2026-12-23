import 'package:playbox/activities/activity_definition.dart';
import 'package:playbox/worlds/world_definition.dart';

/// Compile-time development flags for rough-draft destinations.
///
/// Each flag defaults to `false` so users never see unfinished games. Enable
/// individual games during development with `--dart-define`, for example:
///
/// ```sh
/// fvm flutter run \
///   --dart-define=SHOW_MOVE_AND_GO=true \
///   --dart-define=SHOW_LETTER_FIND=true \
///   --dart-define=SHOW_NUMBER_FIND=true \
///   --dart-define=SHOW_COUNT_PLAY=true
/// ```
class DevFlags {
  /// Creates a [DevFlags] configuration.
  ///
  /// Defaults each flag to its corresponding `--dart-define` value (`false`
  /// when omitted).
  const DevFlags({
    this.showMoveAndGo = const bool.fromEnvironment('SHOW_MOVE_AND_GO'),
    this.showColorSort = const bool.fromEnvironment('SHOW_COLOR_SORT'),
    this.showLetterFind = const bool.fromEnvironment('SHOW_LETTER_FIND'),
    this.showNumberFind = const bool.fromEnvironment('SHOW_NUMBER_FIND'),
    this.showCountPlay = const bool.fromEnvironment('SHOW_COUNT_PLAY'),
  });

  /// Default flags read from `--dart-define` compile-time constants.
  static const DevFlags fromEnvironment = DevFlags();

  /// Convenience configuration with every development flag enabled.
  static const DevFlags allEnabled = DevFlags(
    showMoveAndGo: true,
    showColorSort: true,
    showLetterFind: true,
    showNumberFind: true,
    showCountPlay: true,
  );

  /// Shows the Move & Go runner Activity on the Home Hub.
  final bool showMoveAndGo;

  /// Shows the Color Sort Activity on the Home Hub.
  final bool showColorSort;

  /// Shows the Letter Find Activity on the Home Hub.
  final bool showLetterFind;

  /// Shows the Number Find Activity on the Home Hub.
  final bool showNumberFind;

  /// Shows the Count Play Activity on the Home Hub.
  final bool showCountPlay;

  /// Whether at least one letter Activity is enabled.
  bool get hasAnyLetterActivity => showLetterFind;

  /// Whether at least one number or counting Activity is enabled.
  bool get hasAnyNumberActivity => showNumberFind || showCountPlay;

  /// Whether any Parent Corner Activity setting applies to an enabled game.
  bool get hasAnyActivitySettings =>
      hasAnyLetterActivity || hasAnyNumberActivity;

  /// Returns whether the destination with [id] is enabled.
  bool isWorldEnabled(WorldId id) => switch (id) {
        WorldId.moveAndGo => showMoveAndGo,
        WorldId.colorSort => showColorSort,
        _ => true,
      };

  /// Returns whether the Activity with [id] is enabled.
  bool isActivityEnabled(ActivityId id) => switch (id) {
        ActivityId.coloring => true,
        ActivityId.letterFind => showLetterFind,
        ActivityId.numberFind => showNumberFind,
        ActivityId.countPlay => showCountPlay,
      };

  @override
  bool operator ==(Object other) =>
      other is DevFlags &&
      other.showMoveAndGo == showMoveAndGo &&
      other.showColorSort == showColorSort &&
      other.showLetterFind == showLetterFind &&
      other.showNumberFind == showNumberFind &&
      other.showCountPlay == showCountPlay;

  @override
  int get hashCode => Object.hash(
        showMoveAndGo,
        showColorSort,
        showLetterFind,
        showNumberFind,
        showCountPlay,
      );
}
