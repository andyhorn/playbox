import 'package:flutter/foundation.dart';
import 'package:playbox/ports/settings_store.dart';

/// Display letter casing for Letter Find Choice Tiles (Parent Corner setting).
enum LetterCase {
  /// Uppercase glyphs (`A`–`Z`).
  uppercase,

  /// Uppercase + lowercase pairs (`Aa`–`Zz`).
  upperAndLower,

  /// Lowercase glyphs (`a`–`z`).
  lowercase,
}

/// Spoken prompt mode for Letter Find (Parent Corner setting).
enum LetterPromptMode {
  /// Prompt by letter name (`"Find A!"`).
  letterName,

  /// Prompt by isolated US phonics sound (`"Find /æ/!"`).
  phonicsSound,
}

/// Active numeral range for Number Find and Count Play (Parent Corner setting).
enum NumberRange {
  /// Numerals `1`–`5`.
  oneToFive(5),

  /// Numerals `1`–`10`.
  oneToTen(10);

  const NumberRange(this.maxValue);

  /// Highest numeral included in this range.
  final int maxValue;
}

/// Persistence keys used by [ActivitySettingsController].
abstract final class ActivitySettingsKeys {
  static const String letterCase = 'letterCase';
  static const String letterPromptMode = 'letterPromptMode';
  static const String numberRange = 'numberRange';
}

/// Pure-Dart controller for Parent Corner Activity settings:
/// Letter Case, Letter Prompt Mode, and Number Range.
class ActivitySettingsController extends ChangeNotifier {
  /// Creates an [ActivitySettingsController] hydrated from [settings] with
  /// safe default fallbacks and zero writes on construction.
  ActivitySettingsController({required SettingsStore settings})
      : _settings = settings,
        _letterCase = _parseLetterCase(
          settings.getString(ActivitySettingsKeys.letterCase),
        ),
        _letterPromptMode = _parseLetterPromptMode(
          settings.getString(ActivitySettingsKeys.letterPromptMode),
        ),
        _numberRange = _parseNumberRange(
          settings.getString(ActivitySettingsKeys.numberRange),
        );

  final SettingsStore _settings;

  LetterCase _letterCase;
  LetterPromptMode _letterPromptMode;
  NumberRange _numberRange;

  /// Active Letter Find tile casing (`ABC`, `Aa`, or `abc`).
  LetterCase get letterCase => _letterCase;

  /// Active Letter Find spoken prompt mode (`Letter Names` or `Phonics Sounds`).
  LetterPromptMode get letterPromptMode => _letterPromptMode;

  /// Active Number Find and Count Play numeral range (`1–5` or `1–10`).
  NumberRange get numberRange => _numberRange;

  /// Updates [letterCase], persists it, and notifies listeners if changed.
  void setLetterCase(LetterCase value) {
    if (value == _letterCase) return;
    _letterCase = value;
    _settings.setString(ActivitySettingsKeys.letterCase, value.name);
    notifyListeners();
  }

  /// Updates [letterPromptMode], persists it, and notifies listeners if changed.
  void setLetterPromptMode(LetterPromptMode value) {
    if (value == _letterPromptMode) return;
    _letterPromptMode = value;
    _settings.setString(ActivitySettingsKeys.letterPromptMode, value.name);
    notifyListeners();
  }

  /// Updates [numberRange], persists it, and notifies listeners if changed.
  void setNumberRange(NumberRange value) {
    if (value == _numberRange) return;
    _numberRange = value;
    _settings.setString(ActivitySettingsKeys.numberRange, value.name);
    notifyListeners();
  }

  static LetterCase _parseLetterCase(String? raw) {
    for (final value in LetterCase.values) {
      if (value.name == raw) return value;
    }
    return LetterCase.uppercase;
  }

  static LetterPromptMode _parseLetterPromptMode(String? raw) {
    for (final value in LetterPromptMode.values) {
      if (value.name == raw) return value;
    }
    return LetterPromptMode.letterName;
  }

  static NumberRange _parseNumberRange(String? raw) {
    for (final value in NumberRange.values) {
      if (value.name == raw) return value;
    }
    return NumberRange.oneToFive;
  }
}
