import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:playbox/activities/activity_assets.dart';
import 'package:playbox/controllers/parent_settings_controller.dart';
import 'package:playbox/ports/audio_port.dart';
import 'package:playbox/ports/clock.dart';
import 'package:playbox/ports/voice_port.dart';

/// Content mode for [FindActivityController] (shared by Letter Find and Number Find).
enum FindActivityMode {
  /// English letters `A`–`Z`.
  letters,

  /// Numerals `1`–`5` or `1`–`10`.
  numbers,
}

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

/// High-level lifecycle phase of a Find Activity session.
enum FindActivityPhase {
  /// Waiting for the child to tap the prompted Choice Tile.
  prompting,

  /// Celebrating a correct tap with reinforcement speech and anchor reveal.
  celebrating,

  /// Dimmed starry Wind-Down sleep state until Wake Up.
  sleeping,
}

/// Immutable Choice Tile model presented on the Find Activity stage.
final class FindChoiceTile {
  /// Creates a Choice Tile with canonical [key], [displayLabel], and [isTarget].
  const FindChoiceTile({
    required this.key,
    required this.displayLabel,
    required this.isTarget,
  });

  /// Canonical item identifier (`A`–`Z` for letters, `1`–`10` for numbers).
  final String key;

  /// Glyph string rendered on the ivory Choice Tile.
  final String displayLabel;

  /// Whether this Choice Tile matches the active Prompt target.
  final bool isTarget;

  @override
  bool operator ==(Object other) =>
      other is FindChoiceTile &&
      other.key == key &&
      other.displayLabel == displayLabel &&
      other.isTarget == isTarget;

  @override
  int get hashCode => Object.hash(key, displayLabel, isTarget);

  @override
  String toString() =>
      'FindChoiceTile(key: $key, displayLabel: $displayLabel, isTarget: $isTarget)';
}

/// Transient visual effects emitted by [FindActivityController] for the Flame canvas.
sealed class FindActivityEffect {
  const FindActivityEffect();
}

/// Gentle horizontal wobble on a non-target Choice Tile after a miss.
final class TileMissWobbleEffect extends FindActivityEffect {
  const TileMissWobbleEffect({
    required this.tileKey,
    required this.missCount,
  });

  /// Canonical key of the tapped non-target Choice Tile.
  final String tileKey;

  /// Cumulative misses on the current Prompt (`1`, `2`, `3`, ...).
  final int missCount;
}

/// Subtle single pulse on the target Choice Tile during a gentle idle nudge.
final class TargetIdlePulseEffect extends FindActivityEffect {
  const TargetIdlePulseEffect({required this.targetKey});

  /// Canonical key of the active target Choice Tile.
  final String targetKey;
}

/// Golden glow, sparkles, optional anchor reveal, and optional 5-prompt finale.
final class TargetSuccessEffect extends FindActivityEffect {
  const TargetSuccessEffect({
    required this.targetKey,
    required this.anchor,
    required this.isFinale,
    required this.quietMode,
  });

  /// Canonical key of the matched target Choice Tile.
  final String targetKey;

  /// Revealed US-phonics anchor metadata for Letter Find, or `null` for Number Find.
  final LetterAnchor? anchor;

  /// Whether this completion finishes a 5-prompt mini-round finale.
  final bool isFinale;

  /// Whether Quiet Mode asks the canvas to tone down sparkle intensity.
  final bool quietMode;
}

/// Gentle Zzz reaction when tapping the sleeping Wind-Down stage.
final class SleepyTapEffect extends FindActivityEffect {
  const SleepyTapEffect({required this.isYawn});

  /// Whether the alternating sleepy sound cue was [SoundCue.windDownYawn].
  final bool isYawn;
}

/// Pure-Dart state and pacing controller shared by **Letter Find** and **Number Find**.
class FindActivityController extends ChangeNotifier {
  /// Creates a Find Activity controller for [mode].
  FindActivityController({
    required this.mode,
    required this._audio,
    required this._voice,
    required this._clock,
    required this._parentSettings,
    LetterCase initialLetterCase = LetterCase.uppercase,
    LetterPromptMode initialLetterPromptMode = LetterPromptMode.letterName,
    NumberRange initialNumberRange = NumberRange.oneToFive,
    math.Random? random,
    bool autoStart = true,
  })  : _letterCase = initialLetterCase,
        _letterPromptMode = initialLetterPromptMode,
        _numberRange = initialNumberRange,
        _random = random ?? math.Random() {
    _parentSettings.addListener(_handleParentSettingsChanged);
    _wasWindDownActive = _parentSettings.windDownActive;
    if (autoStart) {
      enter();
    }
  }

  /// Canonical English alphabet (`A`–`Z`).
  static const List<String> alphabet = [
    'A', 'B', 'C', 'D', 'E', 'F', 'G', 'H', 'I', 'J', 'K', 'L', 'M',
    'N', 'O', 'P', 'Q', 'R', 'S', 'T', 'U', 'V', 'W', 'X', 'Y', 'Z',
  ];

  /// Mirror/visual confusion pairs that must never appear together on screen.
  static const Set<String> mirrorForbiddenPairs = {
    'B|D',
    'D|B',
    'P|Q',
    'Q|P',
    'M|W',
    'W|M',
    '6|9',
    '9|6',
  };

  /// Minimum interval between accepted taps to filter toddler bounce micro-taps.
  static const Duration bounceDebounceDuration = Duration(milliseconds: 350);

  /// Pause after reinforcement voice completes before advancing to the next Prompt.
  static const Duration postVoiceAdvanceDelay = Duration(milliseconds: 900);

  /// Idle duration before each gentle nudge beat (~7s).
  static const Duration idleNudgeInterval = Duration(seconds: 7);

  /// Inactivity timeout before a scheduled Wind-Down puts an unfinished Prompt to sleep.
  static const Duration windDownGraceInactivityTimeout = Duration(seconds: 15);

  /// Number of completed Prompts per calm mini-round finale.
  static const int promptsPerMiniRound = 5;

  /// Active content mode (`letters` or `numbers`).
  final FindActivityMode mode;

  final AudioPort _audio;
  final VoicePort _voice;
  final Clock _clock;
  final ParentSettingsController _parentSettings;
  final math.Random _random;

  final StreamController<FindActivityEffect> _effectsController =
      StreamController<FindActivityEffect>.broadcast();

  final List<String> _bag = <String>[];
  String? _lastTargetKey;

  LetterCase _letterCase;
  LetterPromptMode _letterPromptMode;
  NumberRange _numberRange;

  FindActivityPhase _phase = FindActivityPhase.prompting;
  String _targetKey = '';
  List<FindChoiceTile> _choices = const <FindChoiceTile>[];
  LetterAnchor? _revealedAnchor;
  int _promptNumberInRound = 1;
  int _completedPromptCount = 0;
  int _missCount = 0;

  bool _started = false;
  bool _paused = false;
  bool _disposed = false;
  bool _isSpeaking = false;
  int _speakSerial = 0;
  bool _pendingSpeakOnResume = false;

  DateTime? _lastTapAt;
  double _idleElapsedSeconds = 0;
  int _idleNudgeStage = 0;
  double? _postVoiceCountdownSeconds;

  bool _wasWindDownActive = false;
  bool _pendingWindDownSleep = false;
  double _windDownGraceElapsedSeconds = 0;
  bool _nextSleepCueIsYawn = true;

  /// Broadcast stream of transient visual effects for the Flame canvas.
  Stream<FindActivityEffect> get effects => _effectsController.stream;

  /// Current Activity lifecycle phase.
  FindActivityPhase get phase => _phase;

  /// Whether the stage is currently in Wind-Down sleep.
  bool get isSleeping => _phase == FindActivityPhase.sleeping;

  /// Whether a scheduled Wind-Down has expired and is waiting for the active Prompt to finish.
  bool get isPendingWindDownSleep => _pendingWindDownSleep;

  /// Whether inputs are currently locked (during celebration or sleep).
  bool get isInputLocked => _phase != FindActivityPhase.prompting || _paused;

  /// Whether the controller is currently paused (e.g., while Parent Corner is open).
  bool get isPaused => _paused;

  /// Whether a spoken Prompt or reinforcement clip is currently playing.
  bool get isSpeaking => _isSpeaking;

  /// Whether Quiet Mode is currently enabled.
  bool get quietMode => _parentSettings.quietMode;

  /// Active Letter Find display case setting.
  LetterCase get letterCase => _letterCase;

  /// Active Letter Find spoken prompt mode setting.
  LetterPromptMode get letterPromptMode => _letterPromptMode;

  /// Active Number Find numeral range setting.
  NumberRange get numberRange => _numberRange;

  /// Canonical key of the active Prompt target (`A`–`Z` or `1`–`10`).
  String get targetKey => _targetKey;

  /// Ordered list of the 3 Choice Tiles currently shown on stage.
  List<FindChoiceTile> get choices => List<FindChoiceTile>.unmodifiable(_choices);

  /// Revealed US-phonics anchor during Letter Find celebration, or `null`.
  LetterAnchor? get revealedAnchor => _revealedAnchor;

  /// 1-based position within the current 5-prompt mini-round (`1`–`5`).
  int get promptNumberInRound => _promptNumberInRound;

  /// Total Prompts completed in this session.
  int get completedPromptCount => _completedPromptCount;

  /// Cumulative non-target taps on the current Prompt.
  int get missCount => _missCount;

  /// Progressive miss spotlight level:
  /// - `0`: no spotlight (0 or 1 miss)
  /// - `1`: gentle target glow (2 misses)
  /// - `2`: target glow + dimmed non-target tiles (3+ misses)
  int get spotlightLevel {
    if (_missCount >= 3) return 2;
    if (_missCount == 2) return 1;
    return 0;
  }

  /// Starts the Activity session, playing the entry chime and first Prompt
  /// (or entering sleeping state immediately if Wind-Down is already active).
  void enter() {
    if (_disposed || _started) return;
    _started = true;

    if (_parentSettings.windDownActive) {
      _preparePromptTiles();
      _audio.play(SoundCue.windDownChime, intensity: SoundIntensity.standard);
      _enterSleep(notify: true);
      return;
    }

    _audio.play(SoundCue.activityEntryChime, intensity: SoundIntensity.standard);
    _startNextPrompt(speakPrompt: true);
  }

  /// Formats [canonicalKey] for display on a Choice Tile under the current [letterCase].
  String displayLabelFor(String canonicalKey) {
    if (mode == FindActivityMode.numbers) {
      return canonicalKey;
    }
    final upper = canonicalKey.toUpperCase();
    final lower = canonicalKey.toLowerCase();
    return switch (_letterCase) {
      LetterCase.uppercase => upper,
      LetterCase.lowercase => lower,
      LetterCase.upperAndLower => '$upper$lower',
    };
  }

  /// Resolves the spoken Prompt [VoiceCue] for [canonicalKey].
  VoiceCue promptCueFor(String canonicalKey) {
    if (mode == FindActivityMode.numbers) {
      return NumberFindPromptCue(int.parse(canonicalKey));
    }
    return switch (_letterPromptMode) {
      LetterPromptMode.letterName => LetterNamePromptCue(canonicalKey),
      LetterPromptMode.phonicsSound => LetterPhonicsPromptCue(canonicalKey),
    };
  }

  /// Resolves the spoken success reinforcement [VoiceCue] for [canonicalKey].
  VoiceCue reinforcementCueFor(String canonicalKey) {
    if (mode == FindActivityMode.numbers) {
      return CountNumberCue(int.parse(canonicalKey));
    }
    return LetterReinforcementCue(canonicalKey);
  }

  /// Replays the active Prompt via [VoicePort] and resets idle nudge timing.
  void replayPrompt() {
    if (_disposed || _paused || _phase != FindActivityPhase.prompting) return;
    if (_targetKey.isEmpty) return;
    _idleElapsedSeconds = 0;
    _idleNudgeStage = 0;
    _windDownGraceElapsedSeconds = 0;
    _speak(promptCueFor(_targetKey));
  }

  /// Handles a Choice Tile tap for [tileKey].
  ///
  /// Returns `true` if [tileKey] matched the active target, `false` otherwise.
  bool tapTile(String tileKey) {
    if (_disposed || _paused) return false;
    if (isSleeping) {
      handleSleepyTap();
      return false;
    }
    if (_phase != FindActivityPhase.prompting) return false;

    final now = _clock.now();
    if (_lastTapAt != null &&
        now.difference(_lastTapAt!) < bounceDebounceDuration) {
      return false;
    }
    _lastTapAt = now;
    _idleElapsedSeconds = 0;
    _idleNudgeStage = 0;
    _windDownGraceElapsedSeconds = 0;

    FindChoiceTile? tapped;
    for (final choice in _choices) {
      if (choice.key == tileKey) {
        tapped = choice;
        break;
      }
    }
    if (tapped == null) return false;

    if (tapped.isTarget) {
      _handleCorrectTap(tapped);
      return true;
    }

    _handleMissTap(tapped);
    return false;
  }

  /// Handles a tap while sleeping during Wind-Down (alternating yawn/chime + Zzz).
  void handleSleepyTap() {
    if (_disposed || !isSleeping) return;
    final isYawn = _nextSleepCueIsYawn;
    _nextSleepCueIsYawn = !_nextSleepCueIsYawn;
    _audio.play(
      isYawn ? SoundCue.windDownYawn : SoundCue.windDownChime,
      intensity: SoundIntensity.standard,
    );
    _emitEffect(SleepyTapEffect(isYawn: isYawn));
  }

  /// Advances Activity timers by [dtSeconds] (driven by Flame's `update(dt)` loop).
  void tick(double dtSeconds) {
    if (_disposed || _paused || dtSeconds <= 0) return;

    if (_phase == FindActivityPhase.celebrating) {
      final remaining = _postVoiceCountdownSeconds;
      if (remaining != null) {
        final nextRemaining = remaining - dtSeconds;
        if (nextRemaining <= 0) {
          _postVoiceCountdownSeconds = null;
          _completeCelebrationAdvance();
        } else {
          _postVoiceCountdownSeconds = nextRemaining;
        }
      }
      return;
    }

    if (_phase != FindActivityPhase.prompting) return;

    if (_pendingWindDownSleep) {
      _windDownGraceElapsedSeconds += dtSeconds;
      if (_windDownGraceElapsedSeconds >=
          windDownGraceInactivityTimeout.inMilliseconds / 1000.0) {
        _enterSleep(notify: true);
        return;
      }
    }

    if (_isSpeaking) return;

    _idleElapsedSeconds += dtSeconds;
    final intervalSeconds = idleNudgeInterval.inMilliseconds / 1000.0;
    if (_idleNudgeStage == 0 && _idleElapsedSeconds >= intervalSeconds) {
      _idleElapsedSeconds = 0;
      if (_parentSettings.quietMode) {
        // Quiet Mode: visual-only single pulse, skipping spoken prompt repeat.
        _idleNudgeStage = 2;
        _emitEffect(TargetIdlePulseEffect(targetKey: _targetKey));
      } else {
        _idleNudgeStage = 1;
        _speak(promptCueFor(_targetKey));
      }
    } else if (_idleNudgeStage == 1 && _idleElapsedSeconds >= intervalSeconds) {
      _idleElapsedSeconds = 0;
      _idleNudgeStage = 2;
      _emitEffect(TargetIdlePulseEffect(targetKey: _targetKey));
    }
  }

  /// Pauses all Activity timers and stops in-flight speech (e.g., Parent Corner opened).
  void pause() {
    if (_disposed || _paused) return;
    _paused = true;
    _speakSerial++;
    _isSpeaking = false;
    unawaited(_voice.stop());
    notifyListeners();
  }

  /// Resumes Activity timers after [pause] (e.g., Parent Corner closed).
  void resume() {
    if (_disposed || !_paused) return;
    _paused = false;

    if (_phase == FindActivityPhase.sleeping) {
      notifyListeners();
      return;
    }

    if (_pendingSpeakOnResume && _targetKey.isNotEmpty) {
      _pendingSpeakOnResume = false;
      _speak(promptCueFor(_targetKey));
      return;
    }

    if (_phase == FindActivityPhase.celebrating &&
        _postVoiceCountdownSeconds == null) {
      _postVoiceCountdownSeconds =
          postVoiceAdvanceDelay.inMilliseconds / 1000.0;
    }
    notifyListeners();
  }

  /// Live-updates Letter Find Choice Tile casing without resetting the active Prompt.
  void setLetterCase(LetterCase next) {
    if (_disposed || _letterCase == next) return;
    _letterCase = next;
    if (_choices.isNotEmpty) {
      _choices = [
        for (final choice in _choices)
          FindChoiceTile(
            key: choice.key,
            displayLabel: displayLabelFor(choice.key),
            isTarget: choice.isTarget,
          ),
      ];
    }
    notifyListeners();
  }

  /// Live-updates Letter Find spoken prompt mode (takes effect on next Prompt and Speaker replay).
  void setLetterPromptMode(LetterPromptMode next) {
    if (_disposed || _letterPromptMode == next) return;
    _letterPromptMode = next;
    notifyListeners();
  }

  /// Live-updates the active Number Find range, rebuilding the shuffle bag and
  /// immediately swapping only when narrowing invalidates an on-screen `6–10` tile.
  void setNumberRange(NumberRange next) {
    if (_disposed || _numberRange == next) return;
    _numberRange = next;
    _bag.clear();

    if (mode == FindActivityMode.numbers &&
        _phase == FindActivityPhase.prompting &&
        _choices.isNotEmpty) {
      final invalidated = _choices.any(
        (tile) => (int.tryParse(tile.key) ?? 0) > _numberRange.maxValue,
      );
      if (invalidated) {
        if (_paused) {
          _startNextPrompt(speakPrompt: false);
          _pendingSpeakOnResume = true;
        } else {
          _startNextPrompt(speakPrompt: true);
        }
        return;
      }
    }

    notifyListeners();
  }

  void _handleCorrectTap(FindChoiceTile targetTile) {
    _phase = FindActivityPhase.celebrating;
    _completedPromptCount++;
    _postVoiceCountdownSeconds = null;
    final isFinale = _promptNumberInRound >= promptsPerMiniRound;

    _audio.play(
      SoundCue.activityCorrectChime,
      intensity: SoundIntensity.standard,
    );
    if (isFinale) {
      _audio.play(
        SoundCue.activityRoundFinaleChime,
        intensity: SoundIntensity.standard,
      );
    }

    final anchor = mode == FindActivityMode.letters
        ? ActivityAssets.anchorForLetter(targetTile.key)
        : null;
    _revealedAnchor = anchor;

    _emitEffect(
      TargetSuccessEffect(
        targetKey: targetTile.key,
        anchor: anchor,
        isFinale: isFinale,
        quietMode: _parentSettings.quietMode,
      ),
    );
    notifyListeners();

    _speak(
      reinforcementCueFor(targetTile.key),
      onFinished: (result) {
        if (result != VoicePlayResult.completed) return;
        if (_phase != FindActivityPhase.celebrating) return;
        _postVoiceCountdownSeconds =
            postVoiceAdvanceDelay.inMilliseconds / 1000.0;
      },
    );
  }

  void _handleMissTap(FindChoiceTile missedTile) {
    _missCount++;
    _audio.play(
      SoundCue.activityWrongPlunk,
      intensity: SoundIntensity.standard,
    );
    _emitEffect(
      TileMissWobbleEffect(
        tileKey: missedTile.key,
        missCount: _missCount,
      ),
    );
    notifyListeners();
    _speak(promptCueFor(_targetKey));
  }

  void _completeCelebrationAdvance() {
    if (_pendingWindDownSleep || _parentSettings.windDownActive) {
      _enterSleep(notify: true);
      return;
    }

    final wasFinale = _promptNumberInRound >= promptsPerMiniRound;
    _promptNumberInRound = wasFinale ? 1 : _promptNumberInRound + 1;
    _startNextPrompt(speakPrompt: true);
  }

  void _startNextPrompt({required bool speakPrompt}) {
    _phase = FindActivityPhase.prompting;
    _missCount = 0;
    _revealedAnchor = null;
    _idleElapsedSeconds = 0;
    _idleNudgeStage = 0;
    _postVoiceCountdownSeconds = null;
    _preparePromptTiles();
    notifyListeners();

    if (speakPrompt && !_paused) {
      _speak(promptCueFor(_targetKey));
    }
  }

  void _preparePromptTiles() {
    _targetKey = _drawNextTarget();
    final keys = _buildMirrorSafeChoices(_targetKey);
    _choices = [
      for (final key in keys)
        FindChoiceTile(
          key: key,
          displayLabel: displayLabelFor(key),
          isTarget: key == _targetKey,
        ),
    ];
  }

  List<String> _activePool() {
    if (mode == FindActivityMode.letters) {
      return alphabet;
    }
    return List<String>.generate(_numberRange.maxValue, (i) => '${i + 1}');
  }

  String _drawNextTarget() {
    if (_bag.isEmpty) {
      _bag.addAll(_activePool());
      _bag.shuffle(_random);
      if (_bag.length > 1 && _bag.last == _lastTargetKey) {
        final swap = _bag.first;
        _bag[0] = _bag.last;
        _bag[_bag.length - 1] = swap;
      }
    }
    final next = _bag.removeLast();
    _lastTargetKey = next;
    return next;
  }

  List<String> _buildMirrorSafeChoices(String target) {
    final candidates = _activePool().where((item) {
      if (item == target) return false;
      if (_isMirrorPair(target, item)) return false;
      return true;
    }).toList()
      ..shuffle(_random);

    final chosen = <String>[target];
    for (final candidate in candidates) {
      final collides = chosen.any(
        (existing) => _isMirrorPair(existing, candidate),
      );
      if (collides) continue;
      chosen.add(candidate);
      if (chosen.length == 3) break;
    }
    chosen.shuffle(_random);
    return chosen;
  }

  static bool _isMirrorPair(String a, String b) =>
      mirrorForbiddenPairs.contains('${a.toUpperCase()}|${b.toUpperCase()}');

  void _handleParentSettingsChanged() {
    if (_disposed) return;
    final windDownActive = _parentSettings.windDownActive;
    final windDownChanged = windDownActive != _wasWindDownActive;
    _wasWindDownActive = windDownActive;

    if (!windDownChanged) {
      notifyListeners();
      return;
    }

    if (windDownActive) {
      if (_parentSettings.windDownTriggeredImmediately) {
        _enterSleep(notify: true);
      } else if (_phase != FindActivityPhase.sleeping) {
        _pendingWindDownSleep = true;
        _windDownGraceElapsedSeconds = 0;
        notifyListeners();
      }
      return;
    }

    // Wake Up / cancel Wind-Down.
    _pendingWindDownSleep = false;
    _windDownGraceElapsedSeconds = 0;
    if (_phase == FindActivityPhase.sleeping) {
      _promptNumberInRound = 1;
      _lastTapAt = null;
      _audio.play(
        SoundCue.activityEntryChime,
        intensity: SoundIntensity.standard,
      );
      _startNextPrompt(speakPrompt: true);
    } else {
      notifyListeners();
    }
  }

  void _enterSleep({required bool notify}) {
    _phase = FindActivityPhase.sleeping;
    _pendingWindDownSleep = false;
    _windDownGraceElapsedSeconds = 0;
    _postVoiceCountdownSeconds = null;
    _idleElapsedSeconds = 0;
    _idleNudgeStage = 0;
    _pendingSpeakOnResume = false;
    _revealedAnchor = null;
    _missCount = 0;
    _speakSerial++;
    _isSpeaking = false;
    unawaited(_voice.stop());
    if (notify) {
      notifyListeners();
    }
  }

  void _speak(
    VoiceCue cue, {
    void Function(VoicePlayResult result)? onFinished,
  }) {
    final serial = ++_speakSerial;
    _isSpeaking = true;
    notifyListeners();

    unawaited(
      _voice.speak(cue).then((result) {
        if (_disposed || serial != _speakSerial) return;
        _isSpeaking = false;
        onFinished?.call(result);
        notifyListeners();
      }),
    );
  }

  void _emitEffect(FindActivityEffect effect) {
    if (!_effectsController.isClosed) {
      _effectsController.add(effect);
    }
  }

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _parentSettings.removeListener(_handleParentSettingsChanged);
    _speakSerial++;
    _isSpeaking = false;
    unawaited(_voice.stop());
    unawaited(_effectsController.close());
    super.dispose();
  }
}
