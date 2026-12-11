import 'dart:async';
import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:playbox/controllers/parent_settings_controller.dart';
import 'package:playbox/ports/audio_port.dart';
import 'package:playbox/ports/clock.dart';

/// Four canonical movement directions prompted in the Move & Go Activity.
enum MoveDirection {
  /// Dodge or hop to the left.
  left,

  /// Dodge or hop to the right.
  right,

  /// Big joyful jump upward over a log or puddle.
  up,

  /// Silly low crouch downward under an overhanging branch or arch.
  down,
}

/// Scenic themed course environment rendered along the Move & Go path.
enum MoveAndGoEnvironment {
  /// Sunlit meadow and woodland trail with logs, branches, and boulders.
  forestTrail,

  /// Cheerful daytime city street with cars, pedestrians, pets, cafe awnings, and traffic lights.
  cityStreet,
}

/// Specific themed obstacle approaching the runner for the active Prompt.
enum MoveAndGoObstacleKind {
  /// Fallen mossy log and puddle on the forest trail (Jump Up).
  forestLog,

  /// Low overhanging leafy tree bough bridging the forest trail (Duck Down).
  forestBranch,

  /// Mossy fallen hollow tree trunk arch spanning the forest trail (Duck Down).
  forestLogArch,

  /// Chunky mossy forest boulder and woodland bush blocking a lane (Go Left / Go Right).
  forestBoulder,

  /// Bright cartoon car cruising in a city lane (Go Left / Go Right).
  cityCar,

  /// Friendly strolling pedestrian in a city lane (Go Left / Go Right).
  cityPerson,

  /// Playful puppy trotting across the city crosswalk (Jump Up).
  cityPet,

  /// Colorful red-and-white striped cafe awning stretched across the street (Duck Down).
  cityAwning,

  /// Overhead city traffic signal gantry hanging across the street (Duck Down).
  cityTrafficLight,
}

/// High-level lifecycle phase of the Move & Go Activity loop.
enum MoveAndGoPhase {
  /// Waiting for the child to respond to the active directional Prompt.
  prompting,

  /// Playing the exaggerated runner reaction to a matching directional press.
  reacting,

  /// Runner collided with an obstacle, path paused for head-rub & jump-up recovery.
  stumbled,

  /// Playing the brief 5-Prompt joyful rainbow dance and confetti burst.
  celebrating,

  /// Dimmed starry-night Wind-Down sleep state until Wake Up.
  sleeping,
}

/// Expressive animation pose rendered for the Move & Go trail runner.
enum RunnerPose {
  /// Upbeat continuous jog along the adventure path.
  jogging,

  /// Exaggerated dodge hop to the left lane.
  dodgeLeft,

  /// Exaggerated dodge hop to the right lane.
  dodgeRight,

  /// High parabolic jump upward over an obstacle.
  jumpUp,

  /// Silly low squash crouch sliding under an overhead branch.
  duckDown,

  /// Playful little wiggle left when exploring a non-prompted button.
  wiggleLeft,

  /// Playful little wiggle right when exploring a non-prompted button.
  wiggleRight,

  /// Playful little hop wiggle up when exploring a non-prompted button.
  wiggleUp,

  /// Playful little wiggle duck down when exploring a non-prompted button.
  wiggleDown,

  /// Comical fallen tumble on the stopped path rubbing the back of their head.
  fallenRubbingHead,

  /// Cheerful spring back up onto their feet to resume running.
  jumpingBackUp,

  /// Joyful rainbow celebration dance after 5 completed Prompts.
  celebrateDance,

  /// Cozy sleeping pose during Wind-Down.
  sleeping,
}

/// Transient visual effects emitted by [MoveAndGoController] for the Flame canvas.
enum MoveAndGoEffectType {
  /// Synchronized new directional Prompt visual cue.
  promptCue,

  /// Calm periodic Prompt nudge re-pulsing the active visual cue.
  promptNudge,

  /// Sparkles and celebration burst for a matching directional action.
  stepReward,

  /// Playful bounce/wiggle for tapping a non-prompted arrow button.
  gentleWiggle,

  /// Playful bounce and sparkle when tapping directly on the runner.
  runnerBounce,

  /// Comical dizzy cartoon stars and puff when the runner bumps an obstacle.
  stumbleBonk,

  /// Cheerful upward sparkles when the runner springs back up to continue running.
  jumpBackUp,

  /// Joyful 5-Prompt rainbow dance and confetti burst.
  rainbowCelebration,

  /// Soft rising Zzzs during Wind-Down sleep taps.
  sleepyZzz,
}

/// Transient visual effect event emitted on [MoveAndGoController.effects].
class MoveAndGoEffectEvent {
  /// Creates a Move & Go visual effect event at [position].
  const MoveAndGoEffectEvent({
    required this.type,
    required this.position,
    this.direction,
    this.subdued = false,
  });

  /// Kind of visual effect to render on the Move & Go canvas.
  final MoveAndGoEffectType type;

  /// Origin coordinate in virtual `1366×1024` canvas space.
  final Offset position;

  /// Optional movement direction associated with this effect.
  final MoveDirection? direction;

  /// Whether Quiet Mode asks the canvas to soften sparkle intensity.
  final bool subdued;
}

/// Pure-Dart state and pacing controller for the Move & Go directional Activity.
class MoveAndGoController extends ChangeNotifier {
  /// Creates a Move & Go controller bound to [audio], [clock], and [parentSettings].
  MoveAndGoController({
    required this._audio,
    required this._clock,
    required this._parentSettings,
    this.viewportSize = defaultViewportSize,
    MoveAndGoEnvironment initialEnvironment = MoveAndGoEnvironment.cityStreet,
    math.Random? random,
  })  : _environment = initialEnvironment,
        _random = random ?? math.Random() {
    _parentSettings.addListener(_handleParentSettingsChanged);
    if (_parentSettings.windDownActive) {
      _currentObstacleKind = _pickObstacleKind(_environment, _currentDirection);
      _enterSleep(notify: false);
    } else {
      _currentDirection = _pickInitialDirection();
      _currentObstacleKind = _pickObstacleKind(_environment, _currentDirection);
      _phase = MoveAndGoPhase.prompting;
      _runnerPose = RunnerPose.jogging;
      _promptSpoken = false;
      _promptSpeakAt = _clock.now().add(initialPromptDelay);
      _promptPulseVersion = 1;
    }
  }

  /// Fixed virtual landscape viewport dimensions shared across Playbox stages.
  static const Size defaultViewportSize = Size(1366, 1024);

  /// Default center coordinate of the animated trail runner on the adventure path.
  static const Offset defaultRunnerPosition = Offset(683, 640);

  /// Generous radial hit distance around the trail runner for toddler taps.
  static const double runnerHitRadius = 130.0;

  /// Number of completed directional Prompts triggering a rainbow celebration.
  static const int promptsPerCelebration = 5;

  /// Brief pause before speaking the first Prompt so entry audio finishes cleanly.
  static const Duration initialPromptDelay = Duration(milliseconds: 300);

  /// Generous toddler-friendly time for an obstacle to approach from the horizon.
  static const Duration obstacleApproachDuration = Duration(milliseconds: 5200);

  /// Duration of the runner's exaggerated dodge, jump, or duck reaction beat.
  static const Duration reactionDuration = Duration(milliseconds: 700);

  /// Duration of the runner's playful wiggle after pressing a non-prompted arrow.
  static const Duration wiggleDuration = Duration(milliseconds: 420);

  /// Duration the runner sits rubbing their head on the stopped path after a bump.
  static const Duration stumbleRubDuration = Duration(milliseconds: 1200);

  /// Duration of the cheerful jump back up onto their feet before resuming.
  static const Duration jumpBackUpDuration = Duration(milliseconds: 500);

  /// Duration of the joyful 5-Prompt rainbow dance and confetti celebration.
  static const Duration celebrationDuration = Duration(milliseconds: 1200);

  /// Mid-approach interval before gently repeating the active spoken Prompt nudge.
  static const Duration idleRepeatInterval = Duration(milliseconds: 2800);

  /// Returns the bundled offline spoken voice [SoundCue] for [direction].
  static SoundCue spokenCueFor(MoveDirection direction) => switch (direction) {
        MoveDirection.left => SoundCue.moveGoLeft,
        MoveDirection.right => SoundCue.moveGoRight,
        MoveDirection.up => SoundCue.moveJumpUp,
        MoveDirection.down => SoundCue.moveDuckDown,
      };

  final AudioPort _audio;
  final Clock _clock;
  final ParentSettingsController _parentSettings;
  final math.Random _random;

  /// Fixed virtual landscape dimensions for the Move & Go Flame canvas.
  final Size viewportSize;

  final StreamController<MoveAndGoEffectEvent> _effectsController =
      StreamController<MoveAndGoEffectEvent>.broadcast(sync: true);

  MoveDirection _currentDirection = MoveDirection.left;
  MoveAndGoEnvironment _environment;
  MoveAndGoObstacleKind _currentObstacleKind =
      MoveAndGoObstacleKind.forestBoulder;
  bool _nextCitySideIsPerson = false;
  MoveAndGoPhase _phase = MoveAndGoPhase.prompting;
  RunnerPose _runnerPose = RunnerPose.jogging;
  int _completedStreak = 0;
  int _completedCelebrations = 0;
  int _promptPulseVersion = 0;
  double _obstacleProgress = 0.0;
  double _reactionStartObstacleProgress = 0.0;
  double _reactionProgress = 0.0;
  double _stumblePhaseProgress = 0.0;
  bool _promptSpoken = false;
  bool _celebrationPendingAfterReaction = false;
  bool _isWindDownPending = false;
  bool _nextSleepCueIsChime = false;

  DateTime? _promptSpeakAt;
  DateTime? _approachStartedAt;
  DateTime? _nextIdleNudgeAt;
  DateTime? _reactionStartedAt;
  DateTime? _reactionEndsAt;
  DateTime? _wiggleEndsAt;
  DateTime? _stumblePhaseStartedAt;
  DateTime? _stumbleRubEndsAt;
  DateTime? _jumpBackUpEndsAt;
  DateTime? _celebrationEndsAt;

  /// Center coordinate of the animated trail runner in virtual canvas space.
  Offset get runnerPosition => defaultRunnerPosition;

  /// Currently prompted canonical movement direction.
  MoveDirection get currentDirection => _currentDirection;

  /// Active scenic course environment along the Move & Go path.
  MoveAndGoEnvironment get environment => _environment;

  /// Switches the scenic course to [environment] at the player's request.
  ///
  /// The environment never changes on its own. A live Prompt gets an obstacle
  /// from the new environment right away; every other phase picks one when the
  /// next Prompt begins. Re-selecting the active environment is a no-op.
  void selectEnvironment(MoveAndGoEnvironment environment) {
    if (environment == _environment) return;
    _environment = environment;
    if (_phase == MoveAndGoPhase.prompting) {
      _currentObstacleKind = _pickObstacleKind(_environment, _currentDirection);
    }
    notifyListeners();
  }

  /// Active themed obstacle approaching the runner for the current Prompt.
  MoveAndGoObstacleKind get currentObstacleKind => _currentObstacleKind;

  /// Current lifecycle phase of the Move & Go Activity.
  MoveAndGoPhase get phase => _phase;

  /// Current animation pose of the trail runner.
  RunnerPose get runnerPose => _runnerPose;

  /// Number of Prompts completed toward the next 5-Prompt rainbow celebration.
  int get completedStreak => _completedStreak;

  /// Monotonic counter incremented whenever the target arrow glow should pulse.
  int get promptPulseVersion => _promptPulseVersion;

  /// Normalized progress of the approaching obstacle (`0.0` at horizon, `1.0` at runner, zipping past `1.0` during reaction).
  double get obstacleProgress => _obstacleProgress;

  /// Normalized progress in `[0.0, 1.0]` through the active matching reaction animation.
  double get reactionProgress => _reactionProgress;

  /// Normalized progress in `[0.0, 1.0]` through the current stumble recovery beat.
  double get stumblePhaseProgress => _stumblePhaseProgress;

  /// Whether the adventure path should scroll forward on the current frame.
  bool get isPathMoving =>
      _phase != MoveAndGoPhase.stumbled && _phase != MoveAndGoPhase.sleeping;

  /// Whether the runner is currently recovering from an obstacle bump.
  bool get isStumbled => _phase == MoveAndGoPhase.stumbled;

  /// Whether Wind-Down sleep mode is actively hiding controls and dimming the scene.
  bool get isSleeping => _phase == MoveAndGoPhase.sleeping;

  /// Whether Wind-Down is waiting for the active Prompt to finish before sleeping.
  bool get isWindDownPending => _isWindDownPending;

  /// Whether app-wide Quiet Mode is currently enabled.
  bool get isQuietMode => _parentSettings.quietMode;

  /// Whether the Activity is actively waiting on the child to answer a Prompt.
  bool get isPrompting => _phase == MoveAndGoPhase.prompting;

  /// Whether the runner is performing an exaggerated matching-direction reaction.
  bool get isReacting => _phase == MoveAndGoPhase.reacting;

  /// Whether the runner is performing the 5-Prompt rainbow celebration dance.
  bool get isCelebrating => _phase == MoveAndGoPhase.celebrating;

  /// Broadcast stream of transient visual effects for the Flame canvas.
  Stream<MoveAndGoEffectEvent> get effects => _effectsController.stream;

  /// Returns whether [worldPoint] lies within the runner's generous tap hitbox.
  bool isRunnerHit(Offset worldPoint) {
    return (worldPoint - runnerPosition).distance <= runnerHitRadius;
  }

  /// Handles a press of the directional arrow control.
  void pressDirection(MoveDirection direction) {
    if (isSleeping) {
      interactDuringSleep(position: runnerPosition);
      return;
    }
    if (_phase != MoveAndGoPhase.prompting) return;

    final now = _clock.now();
    _promptSpoken = true;
    _promptSpeakAt = null;
    _approachStartedAt ??= now;
    _wiggleEndsAt = null;

    if (direction == _currentDirection) {
      _handleMatchingPress(direction, now);
    } else {
      _handleNonMatchingPress(direction, now);
    }
    notifyListeners();
  }

  /// Handles a direct tap on the animated trail runner on the canvas.
  void tapRunner({Offset? position}) {
    if (isSleeping) {
      interactDuringSleep(position: position ?? runnerPosition);
      return;
    }

    if (_phase == MoveAndGoPhase.prompting) {
      final now = _clock.now();
      _promptSpoken = true;
      _promptSpeakAt = null;
      _approachStartedAt ??= now;
      _promptPulseVersion += 1;
      if (!_isWindDownPending) {
        _nextIdleNudgeAt = now.add(idleRepeatInterval);
      }
      _audio.play(
        spokenCueFor(_currentDirection),
        intensity: SoundIntensity.spokenPrompt,
      );
    }

    _effectsController.add(
      MoveAndGoEffectEvent(
        type: MoveAndGoEffectType.runnerBounce,
        position: position ?? runnerPosition,
        direction: _currentDirection,
        subdued: isQuietMode,
      ),
    );
    notifyListeners();
  }

  /// Plays alternating yawn/chime cues and emits rising Zzzs during Wind-Down.
  void interactDuringSleep({Offset? position}) {
    if (!isSleeping) return;
    final cue =
        _nextSleepCueIsChime ? SoundCue.windDownChime : SoundCue.windDownYawn;
    _nextSleepCueIsChime = !_nextSleepCueIsChime;
    _audio.play(cue, intensity: SoundIntensity.standard);
    _effectsController.add(
      MoveAndGoEffectEvent(
        type: MoveAndGoEffectType.sleepyZzz,
        position: position ?? runnerPosition,
        subdued: isQuietMode,
      ),
    );
  }

  /// Advances time-based Prompt pacing alongside Flame's frame update loop.
  void update(double dt) {
    tick();
  }

  /// Evaluates scheduled spoken Prompts, reaction/celebration beats, and idle nudges.
  void tick() {
    if (isSleeping) return;

    final now = _clock.now();
    var changed = false;

    if (_phase == MoveAndGoPhase.prompting) {
      if (!_promptSpoken && _isExpired(_promptSpeakAt, now)) {
        _promptSpoken = true;
        _promptSpeakAt = null;
        _approachStartedAt = now;
        _obstacleProgress = 0.0;
        _promptPulseVersion += 1;
        _nextIdleNudgeAt =
            _isWindDownPending ? null : now.add(idleRepeatInterval);
        _speakCurrentPrompt(MoveAndGoEffectType.promptCue);
        changed = true;
      }

      if (_wiggleEndsAt != null && _isExpired(_wiggleEndsAt, now)) {
        _wiggleEndsAt = null;
        _runnerPose = RunnerPose.jogging;
        changed = true;
      }

      if (_promptSpoken && _approachStartedAt != null) {
        final elapsedUs = now.difference(_approachStartedAt!).inMicroseconds;
        if (elapsedUs >= obstacleApproachDuration.inMicroseconds) {
          _startStumble(now);
          changed = true;
        } else {
          _obstacleProgress =
              (elapsedUs / obstacleApproachDuration.inMicroseconds)
                  .clamp(0.0, 1.0);
        }
      }

      if (_phase == MoveAndGoPhase.prompting &&
          _promptSpoken &&
          !_isWindDownPending &&
          _isExpired(_nextIdleNudgeAt, now)) {
        _nextIdleNudgeAt = now.add(idleRepeatInterval);
        if (!isQuietMode) {
          _promptPulseVersion += 1;
          _speakCurrentPrompt(MoveAndGoEffectType.promptNudge);
          changed = true;
        }
      }
    } else if (_phase == MoveAndGoPhase.stumbled) {
      if (_runnerPose == RunnerPose.fallenRubbingHead) {
        if (_isExpired(_stumbleRubEndsAt, now)) {
          _stumbleRubEndsAt = null;
          _runnerPose = RunnerPose.jumpingBackUp;
          _stumblePhaseStartedAt = now;
          _stumblePhaseProgress = 0.0;
          _jumpBackUpEndsAt = now.add(jumpBackUpDuration);
          _audio.play(SoundCue.shapeHintPop, intensity: SoundIntensity.standard);
          _effectsController.add(
            MoveAndGoEffectEvent(
              type: MoveAndGoEffectType.jumpBackUp,
              position: runnerPosition,
              direction: _currentDirection,
              subdued: isQuietMode,
            ),
          );
          changed = true;
        } else if (_stumblePhaseStartedAt != null) {
          final elapsedUs =
              now.difference(_stumblePhaseStartedAt!).inMicroseconds;
          _stumblePhaseProgress =
              (elapsedUs / stumbleRubDuration.inMicroseconds).clamp(0.0, 1.0);
        }
      } else if (_runnerPose == RunnerPose.jumpingBackUp) {
        if (_isExpired(_jumpBackUpEndsAt, now)) {
          _jumpBackUpEndsAt = null;
          _stumblePhaseStartedAt = null;
          _stumblePhaseProgress = 0.0;
          if (_isWindDownPending || _parentSettings.windDownActive) {
            _enterSleep(notify: false);
          } else {
            _advanceToNextPrompt(now);
          }
          changed = true;
        } else if (_stumblePhaseStartedAt != null) {
          final elapsedUs =
              now.difference(_stumblePhaseStartedAt!).inMicroseconds;
          _stumblePhaseProgress =
              (elapsedUs / jumpBackUpDuration.inMicroseconds).clamp(0.0, 1.0);
        }
      }
    } else if (_phase == MoveAndGoPhase.reacting) {
      if (_isExpired(_reactionEndsAt, now)) {
        _reactionStartedAt = null;
        _reactionEndsAt = null;
        _reactionProgress = 0.0;
        if (_celebrationPendingAfterReaction) {
          _celebrationPendingAfterReaction = false;
          _startCelebration(now);
        } else if (_isWindDownPending || _parentSettings.windDownActive) {
          _enterSleep(notify: false);
        } else {
          _advanceToNextPrompt(now);
        }
        changed = true;
      } else if (_reactionStartedAt != null) {
        final elapsedUs = now.difference(_reactionStartedAt!).inMicroseconds;
        final fraction = (elapsedUs / reactionDuration.inMicroseconds)
            .clamp(0.0, 1.0);
        _reactionProgress = fraction;
        _obstacleProgress = _reactionStartObstacleProgress +
            (1.4 - _reactionStartObstacleProgress) * fraction;
      }
    } else if (_phase == MoveAndGoPhase.celebrating &&
        _isExpired(_celebrationEndsAt, now)) {
      _celebrationEndsAt = null;
      _completedStreak = 0;
      if (_isWindDownPending || _parentSettings.windDownActive) {
        _enterSleep(notify: false);
      } else {
        _advanceToNextPrompt(now);
      }
      changed = true;
    }

    if (changed) {
      notifyListeners();
    }
  }

  void _handleMatchingPress(MoveDirection direction, DateTime now) {
    _nextIdleNudgeAt = null;
    _completedStreak += 1;

    _audio.play(SoundCue.moveStepReward, intensity: SoundIntensity.standard);
    _effectsController.add(
      MoveAndGoEffectEvent(
        type: MoveAndGoEffectType.stepReward,
        position: runnerPosition,
        direction: direction,
        subdued: isQuietMode,
      ),
    );

    _celebrationPendingAfterReaction =
        _completedStreak >= promptsPerCelebration;
    _phase = MoveAndGoPhase.reacting;
    _runnerPose = _reactionPoseFor(direction);
    _reactionStartedAt = now;
    _reactionEndsAt = now.add(reactionDuration);
    _reactionProgress = 0.0;
    _reactionStartObstacleProgress = _obstacleProgress;
    _approachStartedAt = null;
  }

  void _startStumble(DateTime now) {
    _phase = MoveAndGoPhase.stumbled;
    _runnerPose = RunnerPose.fallenRubbingHead;
    _obstacleProgress = 1.0;
    _reactionProgress = 0.0;
    _stumblePhaseProgress = 0.0;
    _approachStartedAt = null;
    _wiggleEndsAt = null;
    _nextIdleNudgeAt = null;
    _stumblePhaseStartedAt = now;
    _stumbleRubEndsAt = now.add(stumbleRubDuration);
    _jumpBackUpEndsAt = null;
    _audio.play(SoundCue.shapeBounceBack, intensity: SoundIntensity.standard);
    _effectsController.add(
      MoveAndGoEffectEvent(
        type: MoveAndGoEffectType.stumbleBonk,
        position: runnerPosition,
        direction: _currentDirection,
        subdued: isQuietMode,
      ),
    );
  }

  void _startCelebration(DateTime now) {
    _phase = MoveAndGoPhase.celebrating;
    _runnerPose = RunnerPose.celebrateDance;
    _celebrationEndsAt = now.add(celebrationDuration);
    _obstacleProgress = 0.0;
    _reactionProgress = 0.0;
    _audio.play(
      SoundCue.celebrationFanfare,
      intensity: SoundIntensity.loudAlert,
    );
    _audio.play(
      praiseCues[_completedCelebrations % praiseCues.length],
      intensity: SoundIntensity.spokenPrompt,
    );
    _completedCelebrations++;
    _effectsController.add(
      MoveAndGoEffectEvent(
        type: MoveAndGoEffectType.rainbowCelebration,
        position: runnerPosition,
        direction: _currentDirection,
        subdued: isQuietMode,
      ),
    );
  }

  void _handleNonMatchingPress(MoveDirection direction, DateTime now) {
    _runnerPose = _wigglePoseFor(direction);
    _wiggleEndsAt = now.add(wiggleDuration);
    _promptPulseVersion += 1;
    if (!_isWindDownPending) {
      _nextIdleNudgeAt = now.add(idleRepeatInterval);
    }

    _audio.play(SoundCue.moveGentleWiggle, intensity: SoundIntensity.standard);
    _effectsController.add(
      MoveAndGoEffectEvent(
        type: MoveAndGoEffectType.gentleWiggle,
        position: runnerPosition,
        direction: direction,
        subdued: isQuietMode,
      ),
    );
  }

  void _advanceToNextPrompt(DateTime now) {
    _currentDirection = _pickNextDirection(_currentDirection);
    _currentObstacleKind = _pickObstacleKind(_environment, _currentDirection);
    _phase = MoveAndGoPhase.prompting;
    _runnerPose = RunnerPose.jogging;
    _promptSpoken = true;
    _promptSpeakAt = null;
    _approachStartedAt = now;
    _obstacleProgress = 0.0;
    _reactionProgress = 0.0;
    _promptPulseVersion += 1;
    _nextIdleNudgeAt = now.add(idleRepeatInterval);
    _speakCurrentPrompt(MoveAndGoEffectType.promptCue);
  }

  void _speakCurrentPrompt(MoveAndGoEffectType effectType) {
    _audio.play(
      spokenCueFor(_currentDirection),
      intensity: SoundIntensity.spokenPrompt,
    );
    _effectsController.add(
      MoveAndGoEffectEvent(
        type: effectType,
        position: runnerPosition,
        direction: _currentDirection,
        subdued: isQuietMode,
      ),
    );
  }

  MoveDirection _pickInitialDirection() {
    return MoveDirection.values[_random.nextInt(MoveDirection.values.length)];
  }

  MoveDirection _pickNextDirection(MoveDirection previous) {
    final candidates = [
      for (final direction in MoveDirection.values)
        if (direction != previous) direction,
    ];
    return candidates[_random.nextInt(candidates.length)];
  }

  MoveAndGoObstacleKind _pickObstacleKind(
    MoveAndGoEnvironment environment,
    MoveDirection direction,
  ) {
    switch (environment) {
      case MoveAndGoEnvironment.forestTrail:
        return switch (direction) {
          MoveDirection.up => MoveAndGoObstacleKind.forestLog,
          MoveDirection.down => _random.nextBool()
              ? MoveAndGoObstacleKind.forestBranch
              : MoveAndGoObstacleKind.forestLogArch,
          MoveDirection.left ||
          MoveDirection.right =>
            MoveAndGoObstacleKind.forestBoulder,
        };
      case MoveAndGoEnvironment.cityStreet:
        switch (direction) {
          case MoveDirection.up:
            return MoveAndGoObstacleKind.cityPet;
          case MoveDirection.down:
            return _random.nextBool()
                ? MoveAndGoObstacleKind.cityAwning
                : MoveAndGoObstacleKind.cityTrafficLight;
          case MoveDirection.left:
          case MoveDirection.right:
            final kind = _nextCitySideIsPerson
                ? MoveAndGoObstacleKind.cityPerson
                : MoveAndGoObstacleKind.cityCar;
            _nextCitySideIsPerson = !_nextCitySideIsPerson;
            return kind;
        }
    }
  }

  RunnerPose _reactionPoseFor(MoveDirection direction) => switch (direction) {
        MoveDirection.left => RunnerPose.dodgeLeft,
        MoveDirection.right => RunnerPose.dodgeRight,
        MoveDirection.up => RunnerPose.jumpUp,
        MoveDirection.down => RunnerPose.duckDown,
      };

  RunnerPose _wigglePoseFor(MoveDirection direction) => switch (direction) {
        MoveDirection.left => RunnerPose.wiggleLeft,
        MoveDirection.right => RunnerPose.wiggleRight,
        MoveDirection.up => RunnerPose.wiggleUp,
        MoveDirection.down => RunnerPose.wiggleDown,
      };

  void _enterSleep({required bool notify}) {
    _phase = MoveAndGoPhase.sleeping;
    _runnerPose = RunnerPose.sleeping;
    _celebrationPendingAfterReaction = false;
    _isWindDownPending = false;
    _promptSpoken = false;
    _promptSpeakAt = null;
    _approachStartedAt = null;
    _obstacleProgress = 0.0;
    _reactionProgress = 0.0;
    _stumblePhaseProgress = 0.0;
    _nextIdleNudgeAt = null;
    _reactionStartedAt = null;
    _reactionEndsAt = null;
    _wiggleEndsAt = null;
    _stumblePhaseStartedAt = null;
    _stumbleRubEndsAt = null;
    _jumpBackUpEndsAt = null;
    _celebrationEndsAt = null;
    if (notify) {
      notifyListeners();
    }
  }

  void _wakeUpToFreshPrompt() {
    final now = _clock.now();
    _celebrationPendingAfterReaction = false;
    _isWindDownPending = false;
    _completedStreak = 0;
    _currentDirection = _pickNextDirection(_currentDirection);
    _currentObstacleKind = _pickObstacleKind(_environment, _currentDirection);
    _phase = MoveAndGoPhase.prompting;
    _runnerPose = RunnerPose.jogging;
    _promptSpoken = false;
    _promptSpeakAt = now.add(initialPromptDelay);
    _approachStartedAt = null;
    _obstacleProgress = 0.0;
    _reactionProgress = 0.0;
    _stumblePhaseProgress = 0.0;
    _nextIdleNudgeAt = null;
    _reactionStartedAt = null;
    _reactionEndsAt = null;
    _wiggleEndsAt = null;
    _stumblePhaseStartedAt = null;
    _stumbleRubEndsAt = null;
    _jumpBackUpEndsAt = null;
    _celebrationEndsAt = null;
    _promptPulseVersion += 1;
    notifyListeners();
  }

  void _handleParentSettingsChanged() {
    final now = _clock.now();

    if (_parentSettings.windDownActive) {
      if (isSleeping) return;

      final activePromptInProgress =
          (_phase == MoveAndGoPhase.prompting && _promptSpoken) ||
              _phase == MoveAndGoPhase.reacting ||
              _phase == MoveAndGoPhase.stumbled ||
              _phase == MoveAndGoPhase.celebrating;

      if (!_parentSettings.windDownTriggeredImmediately &&
          activePromptInProgress) {
        if (!_isWindDownPending) {
          _isWindDownPending = true;
          _nextIdleNudgeAt = null;
          notifyListeners();
        }
        return;
      }

      _enterSleep(notify: true);
      return;
    }

    if (isSleeping || _isWindDownPending) {
      if (isSleeping) {
        _wakeUpToFreshPrompt();
      } else {
        _isWindDownPending = false;
        if (_phase == MoveAndGoPhase.prompting && _promptSpoken) {
          _nextIdleNudgeAt = now.add(idleRepeatInterval);
        }
        notifyListeners();
      }
      return;
    }

    notifyListeners();
  }

  bool _isExpired(DateTime? deadline, DateTime now) {
    return deadline != null && !now.isBefore(deadline);
  }

  @override
  void dispose() {
    _parentSettings.removeListener(_handleParentSettingsChanged);
    _effectsController.close();
    super.dispose();
  }
}
