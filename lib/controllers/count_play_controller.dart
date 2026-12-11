import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:playbox/activities/activity_assets.dart';
import 'package:playbox/controllers/activity_settings_controller.dart';
import 'package:playbox/controllers/parent_settings_controller.dart';
import 'package:playbox/ports/audio_port.dart';
import 'package:playbox/ports/clock.dart';
import 'package:playbox/ports/voice_port.dart';

export 'package:playbox/controllers/activity_settings_controller.dart'
    show NumberRange;

/// High-level lifecycle phase of the Count Play Activity.
enum CountPlayPhase {
  /// Waiting for the child to drag props into the Drop Zone.
  prompting,

  /// Playing the calm completion celebration and affirmation before advancing.
  celebrating,

  /// Dimmed starry-night Wind-Down sleep state until Wake Up.
  sleeping,
}

/// Semantic state of a single countable Playbox prop in the active Prompt.
class CountPlayPropItem {
  /// Creates an immutable semantic prop item.
  const CountPlayPropItem({
    required this.id,
    required this.isCounted,
    this.settledOrder,
  });

  /// Zero-based semantic identifier (`0 .. targetCount - 1`).
  final int id;

  /// Whether this prop has already been dropped into the Drop Zone.
  final bool isCounted;

  /// Zero-based arrival order inside the Drop Zone, or `null` if uncounted.
  final int? settledOrder;

  /// Returns a copy of this prop item with updated counting state.
  CountPlayPropItem copyWith({
    bool? isCounted,
    int? settledOrder,
  }) {
    return CountPlayPropItem(
      id: id,
      isCounted: isCounted ?? this.isCounted,
      settledOrder: settledOrder ?? this.settledOrder,
    );
  }
}

/// Transient semantic effects emitted by [CountPlayController] for Flame.
enum CountPlayEffectType {
  /// Fresh Prompt started with new props and curated Drop Zone pairing.
  promptStarted,

  /// An uncounted prop snapped into the Drop Zone and incremented the count.
  propCounted,

  /// A partially dragged prop was released outside the Drop Zone and springs back.
  propSpringBack,

  /// An uncounted prop was tapped instead of dragged (Playful tap-wiggle hint).
  propTapWiggle,

  /// An already-counted prop was tapped inside the Drop Zone (soft bounce).
  propCountedBounce,

  /// Idle nudge stage 2 pulsing an uncounted prop after prolonged stillness.
  idleNudgeWiggle,

  /// Calm golden celebration when all target props are counted (plus 5-prompt finale).
  promptCelebration,
}

/// Semantic visual effect event emitted on [CountPlayController.effects].
class CountPlayEffectEvent {
  /// Creates a semantic Count Play effect event.
  const CountPlayEffectEvent({
    required this.type,
    this.propId,
    this.countedCount,
    this.settledOrder,
    this.subdued = false,
    this.isRoundFinale = false,
  });

  /// Kind of visual effect for the Flame stage to render.
  final CountPlayEffectType type;

  /// Semantic prop ID targeted by this effect, if applicable.
  final int? propId;

  /// Updated live count associated with this event, if applicable.
  final int? countedCount;

  /// Zero-based Drop Zone slot order for a newly counted prop, if applicable.
  final int? settledOrder;

  /// Whether Quiet Mode asks the stage to tone down celebration sparkles.
  final bool subdued;

  /// Whether this celebration marks the 5-prompt mini-round finale.
  final bool isRoundFinale;
}

/// Coordinate-free pure-Dart semantic controller for the Count Play Activity.
///
/// Manages shuffle-bag target selection (`1–5` or `1–10`, excluding `0`),
/// curated `(CountPlayDropZone, CountPlayProp)` pairings, spoken voice pacing,
/// 5-prompt mini-round finales, gentle idle nudges, Quiet Mode, pause/resume,
/// and Wind-Down finish-then-sleep transitions without any Flame or pixel state.
class CountPlayController extends ChangeNotifier {
  /// Creates a Count Play controller bound to [audio], [voice], [clock], and [parentSettings].
  CountPlayController({
    required this._audio,
    required this._voice,
    required this._clock,
    required this._parentSettings,
    NumberRange initialRange = NumberRange.oneToFive,
    math.Random? random,
    bool playEntryChime = true,
  })  : _numberRange = initialRange,
        _random = random ?? math.Random() {
    _parentSettings.addListener(_handleParentSettingsChanged);

    if (_parentSettings.windDownActive) {
      _pickNextPairing();
      _targetCount = _nextTarget();
      _resetPropsForTarget(_targetCount);
      _phase = CountPlayPhase.sleeping;
      if (playEntryChime) {
        _audio.play(SoundCue.windDownChime, intensity: SoundIntensity.standard);
      }
    } else {
      if (playEntryChime) {
        _audio.play(
          SoundCue.activityEntryChime,
          intensity: SoundIntensity.standard,
        );
      }
      _startFreshPrompt(notify: false);
    }
  }

  /// Number of completed Prompts in each mini-round finale cycle.
  static const int promptsPerRound = 5;

  /// Calm pause after the celebration voice completes before advancing.
  static const Duration postVoiceAdvanceDelay = Duration(milliseconds: 900);

  /// Idle wait before the first gentle nudge (spoken Prompt repeat, skipped in Quiet Mode).
  static const Duration idlePromptRepeatDelay = Duration(seconds: 7);

  /// Idle wait after the first nudge before wiggling an uncounted prop.
  static const Duration idleWiggleHintDelay = Duration(seconds: 7);

  /// Inactivity fallback during scheduled Wind-Down grace before dimming to sleep.
  static const Duration windDownInactivityFallback = Duration(seconds: 15);

  final AudioPort _audio;
  final VoicePort _voice;
  final Clock _clock;
  final ParentSettingsController _parentSettings;
  final math.Random _random;

  final StreamController<CountPlayEffectEvent> _effectsController =
      StreamController<CountPlayEffectEvent>.broadcast(sync: true);

  final List<int> _targetBag = <int>[];
  final List<CountPlayPropItem> _props = <CountPlayPropItem>[];

  NumberRange _numberRange;
  CountPlayPhase _phase = CountPlayPhase.prompting;
  CountPlayDropZone _currentDropZone = CountPlayDropZone.dumpTruckBed;
  CountPlayProp _currentProp = CountPlayProp.trafficCone;
  bool _hasPickedPairing = false;
  int _lastTarget = -1;
  int _targetCount = 1;
  int _countedCount = 0;
  int _promptIndexInRound = 1;
  int _promptGeneration = 0;
  int _affirmationIndex = 0;
  bool _isSpeaking = false;
  int _voiceSerial = 0;
  bool _isPaused = false;
  bool _needsSpeakOnResume = false;
  bool _isWindDownPending = false;
  bool _celebrationPendingFinale = false;
  bool _disposed = false;

  int _idleNudgeStage = 0;
  DateTime? _nextIdleNudgeAt;
  DateTime? _advanceAt;
  DateTime? _windDownGraceFallbackAt;

  Duration? _pausedIdleRemaining;
  Duration? _pausedAdvanceRemaining;
  Duration? _pausedWindDownGraceRemaining;

  /// Current configured counting range (`1–5` or `1–10`).
  NumberRange get numberRange => _numberRange;

  /// Current lifecycle phase of Count Play.
  CountPlayPhase get phase => _phase;

  /// Target number of props to count on the active Prompt (`1..maxValue`).
  int get targetCount => _targetCount;

  /// Number of props already counted into the Drop Zone (`0..targetCount`).
  int get countedCount => _countedCount;

  /// Current curated open-top Drop Zone container for this Prompt.
  CountPlayDropZone get currentDropZone => _currentDropZone;

  /// Current curated Playbox prop paired with [currentDropZone].
  CountPlayProp get currentProp => _currentProp;

  /// Immutable list of semantic prop items (`0 .. targetCount - 1`).
  List<CountPlayPropItem> get props => List.unmodifiable(_props);

  /// 1-based Prompt index within the current 5-Prompt mini-round (`1..5`).
  int get promptIndexInRound => _promptIndexInRound;

  /// Monotonic counter incremented on every fresh Prompt.
  int get promptGeneration => _promptGeneration;

  /// Whether a spoken voice clip is currently playing on the voice channel.
  bool get isSpeaking => _isSpeaking;

  /// Whether stage interactions are paused (e.g., while Parent Corner is open).
  bool get isPaused => _isPaused;

  /// Whether prop dragging and tapping should be locked.
  bool get isInputLocked => _phase != CountPlayPhase.prompting || _isPaused;

  /// Whether Count Play is currently celebrating a completed Prompt.
  bool get isCelebrating => _phase == CountPlayPhase.celebrating;

  /// Whether Count Play is currently dimmed in Wind-Down sleep.
  bool get isSleeping => _phase == CountPlayPhase.sleeping;

  /// Whether scheduled Wind-Down is waiting for the active Prompt to finish.
  bool get isWindDownPending => _isWindDownPending;

  /// Whether app-wide Quiet Mode is currently enabled.
  bool get isQuietMode => _parentSettings.quietMode;

  /// Broadcast stream of semantic visual effects for the Flame stage.
  Stream<CountPlayEffectEvent> get effects => _effectsController.stream;

  /// Updates the active counting range live (ready for Parent Corner controls).
  ///
  /// Expanding `1–5 → 1–10` or narrowing when the active Prompt is already
  /// within the new range preserves the current Prompt and rebuilds the bag.
  /// Narrowing `1–10 → 1–5` while an active `6–10` Prompt is on screen swaps
  /// to a fresh `1–5` Prompt cleanly.
  void setNumberRange(NumberRange next) {
    if (next == _numberRange) return;
    _numberRange = next;
    _targetBag.clear();

    if (isSleeping) {
      notifyListeners();
      return;
    }

    if (_targetCount > _numberRange.maxValue) {
      if (_isPaused) {
        _startFreshPrompt(notify: true, speakPrompt: false);
        _needsSpeakOnResume = true;
      } else {
        _startFreshPrompt(notify: true);
      }
      return;
    }

    notifyListeners();
  }

  /// Pauses active speech and timers (for example while Parent Corner is open).
  void pause() {
    if (_isPaused) return;
    _isPaused = true;

    final now = _clock.now();
    _pausedIdleRemaining = _remainingDuration(_nextIdleNudgeAt, now);
    _pausedAdvanceRemaining = _remainingDuration(_advanceAt, now);
    _pausedWindDownGraceRemaining =
        _remainingDuration(_windDownGraceFallbackAt, now);

    _nextIdleNudgeAt = null;
    _advanceAt = null;
    _windDownGraceFallbackAt = null;

    if (_phase == CountPlayPhase.celebrating && _pausedAdvanceRemaining == null) {
      // Voice celebration was interrupted by pause; resume into the post-voice beat.
      _pausedAdvanceRemaining = postVoiceAdvanceDelay;
    }

    _stopVoice();
    notifyListeners();
  }

  /// Resumes timers and any pending Prompt speech after [pause].
  void resume() {
    if (!_isPaused) return;
    _isPaused = false;

    if (isSleeping) {
      _clearPausedTimers();
      _needsSpeakOnResume = false;
      notifyListeners();
      return;
    }

    final now = _clock.now();
    if (_pausedIdleRemaining != null && _phase == CountPlayPhase.prompting) {
      _nextIdleNudgeAt = now.add(_pausedIdleRemaining!);
    }
    if (_pausedAdvanceRemaining != null &&
        _phase == CountPlayPhase.celebrating) {
      _advanceAt = now.add(_pausedAdvanceRemaining!);
    }
    if (_pausedWindDownGraceRemaining != null &&
        _isWindDownPending &&
        _phase == CountPlayPhase.prompting) {
      _windDownGraceFallbackAt = now.add(_pausedWindDownGraceRemaining!);
    }
    _clearPausedTimers();

    if (_needsSpeakOnResume && _phase == CountPlayPhase.prompting) {
      _needsSpeakOnResume = false;
      _speak(CountPlayPromptCue(_targetCount));
    }

    notifyListeners();
  }

  /// Replays the current spoken counting Prompt on demand (e.g. Speaker button).
  void replayPrompt() {
    if (isInputLocked) return;
    final now = _clock.now();
    _recordActivity(now);
    _speak(CountPlayPromptCue(_targetCount));
  }

  /// Records that uncounted prop [propId] was dropped into the Drop Zone.
  void dropPropInZone(int propId) {
    if (isInputLocked) return;
    if (!_isValidPropId(propId) || _props[propId].isCounted) return;

    final now = _clock.now();
    final settledOrder = _countedCount;
    _countedCount += 1;
    _props[propId] = _props[propId].copyWith(
      isCounted: true,
      settledOrder: settledOrder,
    );

    _audio.play(SoundCue.activityCountPop, intensity: SoundIntensity.standard);
    _emit(
      CountPlayEffectEvent(
        type: CountPlayEffectType.propCounted,
        propId: propId,
        countedCount: _countedCount,
        settledOrder: settledOrder,
        subdued: isQuietMode,
      ),
    );

    if (_countedCount >= _targetCount) {
      _startCelebration();
    } else {
      _recordActivity(now);
      _speak(CountNumberCue(_countedCount));
    }

    notifyListeners();
  }

  /// Records a partial drag released outside the Drop Zone magnetic snap halo.
  void partialDropProp(int propId) {
    if (isInputLocked) return;
    if (!_isValidPropId(propId) || _props[propId].isCounted) return;

    _recordActivity(_clock.now());
    _emit(
      CountPlayEffectEvent(
        type: CountPlayEffectType.propSpringBack,
        propId: propId,
      ),
    );
    notifyListeners();
  }

  /// Records tapping an uncounted prop instead of dragging it.
  ///
  /// Does not increment [countedCount]; emits a Playful tap-wiggle hint and
  /// gentle feedback guiding the child toward the Drop Zone.
  void tapUncountedProp(int propId) {
    if (isInputLocked) return;
    if (!_isValidPropId(propId) || _props[propId].isCounted) return;

    _recordActivity(_clock.now());
    _audio.play(SoundCue.shapeHintPop, intensity: SoundIntensity.standard);
    _emit(
      CountPlayEffectEvent(
        type: CountPlayEffectType.propTapWiggle,
        propId: propId,
      ),
    );
    notifyListeners();
  }

  /// Records tapping an already-counted prop resting inside the Drop Zone.
  void tapCountedProp(int propId) {
    if (isInputLocked) return;
    if (!_isValidPropId(propId) || !_props[propId].isCounted) return;

    _recordActivity(_clock.now());
    _audio.play(SoundCue.activityCountPop, intensity: SoundIntensity.standard);
    _emit(
      CountPlayEffectEvent(
        type: CountPlayEffectType.propCountedBounce,
        propId: propId,
      ),
    );
    notifyListeners();
  }

  /// Evaluates post-voice auto-advance, gentle idle nudges, and Wind-Down grace fallback.
  void tick() {
    if (_disposed || isSleeping || _isPaused) return;

    final now = _clock.now();
    var changed = false;

    if (_phase == CountPlayPhase.celebrating) {
      if (_isExpired(_advanceAt, now)) {
        _advanceAt = null;
        if (_isWindDownPending || _parentSettings.windDownActive) {
          _enterSleep(notify: false);
        } else {
          _promptIndexInRound =
              _celebrationPendingFinale ? 1 : _promptIndexInRound + 1;
          _celebrationPendingFinale = false;
          _startFreshPrompt(notify: false);
        }
        changed = true;
      }
    } else if (_phase == CountPlayPhase.prompting) {
      if (_isWindDownPending && _isExpired(_windDownGraceFallbackAt, now)) {
        _enterSleep(notify: false);
        changed = true;
      } else if (!_isSpeaking && _isExpired(_nextIdleNudgeAt, now)) {
        if (_idleNudgeStage == 0) {
          _idleNudgeStage = 1;
          _nextIdleNudgeAt = now.add(idleWiggleHintDelay);
          if (!isQuietMode) {
            _speak(CountPlayPromptCue(_targetCount));
          }
          changed = true;
        } else if (_idleNudgeStage == 1) {
          _idleNudgeStage = 2;
          _nextIdleNudgeAt = null;
          final uncounted = _firstUncountedProp();
          if (uncounted != null) {
            _emit(
              CountPlayEffectEvent(
                type: CountPlayEffectType.idleNudgeWiggle,
                propId: uncounted.id,
              ),
            );
          }
          changed = true;
        }
      }
    }

    if (changed) {
      notifyListeners();
    }
  }

  bool _isValidPropId(int propId) => propId >= 0 && propId < _props.length;

  CountPlayPropItem? _firstUncountedProp() {
    for (final prop in _props) {
      if (!prop.isCounted) return prop;
    }
    return null;
  }

  void _recordActivity(DateTime now) {
    _idleNudgeStage = 0;
    _nextIdleNudgeAt = now.add(idlePromptRepeatDelay);
    if (_isWindDownPending) {
      _windDownGraceFallbackAt = now.add(windDownInactivityFallback);
    }
  }

  void _startFreshPrompt({
    required bool notify,
    bool speakPrompt = true,
  }) {
    _advanceAt = null;
    _celebrationPendingFinale = false;
    _phase = CountPlayPhase.prompting;
    _countedCount = 0;
    _promptGeneration += 1;

    _pickNextPairing();
    _targetCount = _nextTarget();
    _resetPropsForTarget(_targetCount);

    final now = _clock.now();
    _idleNudgeStage = 0;
    _nextIdleNudgeAt = now.add(idlePromptRepeatDelay);
    _windDownGraceFallbackAt = _isWindDownPending
        ? now.add(windDownInactivityFallback)
        : null;

    _emit(const CountPlayEffectEvent(type: CountPlayEffectType.promptStarted));

    if (speakPrompt && !_isPaused) {
      _speak(CountPlayPromptCue(_targetCount));
    }

    if (notify) {
      notifyListeners();
    }
  }

  void _startCelebration() {
    _phase = CountPlayPhase.celebrating;
    _nextIdleNudgeAt = null;
    _windDownGraceFallbackAt = null;
    _advanceAt = null;

    final isFinale = _promptIndexInRound >= promptsPerRound;
    _celebrationPendingFinale = isFinale;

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

    _emit(
      CountPlayEffectEvent(
        type: CountPlayEffectType.promptCelebration,
        countedCount: _countedCount,
        subdued: isQuietMode,
        isRoundFinale: isFinale,
      ),
    );

    final finalCount = _countedCount;
    final affirmation = CountingAffirmation
        .values[_affirmationIndex % CountingAffirmation.values.length];
    _affirmationIndex += 1;

    _speak(
      CountNumberCue(finalCount),
      onFinished: (result) {
        if (result == VoicePlayResult.interrupted) return;
        if (_disposed || isSleeping || _isPaused) return;
        if (_phase != CountPlayPhase.celebrating) return;
        _speak(
          CountAffirmationCue(affirmation),
          onFinished: (affirmResult) {
            if (affirmResult == VoicePlayResult.interrupted) return;
            if (_disposed || isSleeping || _isPaused) return;
            if (_phase != CountPlayPhase.celebrating) return;
            _advanceAt = _clock.now().add(postVoiceAdvanceDelay);
          },
        );
      },
    );
  }

  void _speak(
    VoiceCue cue, {
    void Function(VoicePlayResult result)? onFinished,
  }) {
    final serial = ++_voiceSerial;
    _isSpeaking = true;
    notifyListeners();

    unawaited(
      _voice.speak(cue).then((result) {
        if (_disposed || serial != _voiceSerial) return;
        _isSpeaking = false;
        onFinished?.call(result);
        notifyListeners();
      }),
    );
  }

  void _stopVoice() {
    _voiceSerial += 1;
    _isSpeaking = false;
    unawaited(_voice.stop());
  }

  void _enterSleep({required bool notify, bool playChime = false}) {
    _stopVoice();
    _phase = CountPlayPhase.sleeping;
    _isWindDownPending = false;
    _celebrationPendingFinale = false;
    _needsSpeakOnResume = false;
    _nextIdleNudgeAt = null;
    _advanceAt = null;
    _windDownGraceFallbackAt = null;
    _clearPausedTimers();

    if (playChime) {
      _audio.play(SoundCue.windDownChime, intensity: SoundIntensity.standard);
    }

    if (notify) {
      notifyListeners();
    }
  }

  void _handleParentSettingsChanged() {
    if (_disposed) return;

    if (_parentSettings.windDownActive) {
      if (isSleeping) return;
      if (_parentSettings.windDownTriggeredImmediately) {
        _enterSleep(notify: true, playChime: true);
        return;
      }

      if (!_isWindDownPending) {
        _isWindDownPending = true;
        if (_phase == CountPlayPhase.prompting) {
          if (_isPaused) {
            _pausedWindDownGraceRemaining = windDownInactivityFallback;
          } else {
            _windDownGraceFallbackAt =
                _clock.now().add(windDownInactivityFallback);
          }
        }
        notifyListeners();
      }
      return;
    }

    if (isSleeping) {
      _isWindDownPending = false;
      _windDownGraceFallbackAt = null;
      _promptIndexInRound = 1;
      _audio.play(
        SoundCue.activityEntryChime,
        intensity: SoundIntensity.standard,
      );
      if (_isPaused) {
        _startFreshPrompt(notify: true, speakPrompt: false);
        _needsSpeakOnResume = true;
      } else {
        _startFreshPrompt(notify: true);
      }
      return;
    }

    if (_isWindDownPending) {
      _isWindDownPending = false;
      _windDownGraceFallbackAt = null;
      _pausedWindDownGraceRemaining = null;
    }
    notifyListeners();
  }

  int _nextTarget() {
    if (_targetBag.isEmpty) {
      for (var n = 1; n <= _numberRange.maxValue; n++) {
        _targetBag.add(n);
      }
      _targetBag.shuffle(_random);
      if (_targetBag.length > 1 && _targetBag.last == _lastTarget) {
        final first = _targetBag.first;
        _targetBag[0] = _targetBag.last;
        _targetBag[_targetBag.length - 1] = first;
      }
    }
    final picked = _targetBag.removeLast();
    _lastTarget = picked;
    return picked;
  }

  void _pickNextPairing() {
    final zones = CountPlayDropZone.values;
    final zoneCandidates = _hasPickedPairing && zones.length > 1
        ? [for (final zone in zones) if (zone != _currentDropZone) zone]
        : zones;
    final nextZone = zoneCandidates[_random.nextInt(zoneCandidates.length)];

    final curatedProps = ActivityAssets.propsForDropZone(nextZone);
    final propCandidates = _hasPickedPairing && curatedProps.length > 1
        ? [for (final prop in curatedProps) if (prop != _currentProp) prop]
        : curatedProps;
    final nextProp = propCandidates[_random.nextInt(propCandidates.length)];

    _currentDropZone = nextZone;
    _currentProp = nextProp;
    _hasPickedPairing = true;
  }

  void _resetPropsForTarget(int targetCount) {
    _props
      ..clear()
      ..addAll([
        for (var i = 0; i < targetCount; i++)
          CountPlayPropItem(id: i, isCounted: false),
      ]);
  }

  void _clearPausedTimers() {
    _pausedIdleRemaining = null;
    _pausedAdvanceRemaining = null;
    _pausedWindDownGraceRemaining = null;
  }

  Duration? _remainingDuration(DateTime? deadline, DateTime now) {
    if (deadline == null) return null;
    final remaining = deadline.difference(now);
    return remaining.isNegative ? Duration.zero : remaining;
  }

  bool _isExpired(DateTime? deadline, DateTime now) =>
      deadline != null && !now.isBefore(deadline);

  void _emit(CountPlayEffectEvent event) {
    if (!_effectsController.isClosed) {
      _effectsController.add(event);
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _parentSettings.removeListener(_handleParentSettingsChanged);
    _stopVoice();
    _effectsController.close();
    super.dispose();
  }
}
