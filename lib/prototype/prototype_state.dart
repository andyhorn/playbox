import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:playbox/ports/audio_port.dart';
import 'package:playbox/ports/bundled_audio_port.dart';

/// THROWAWAY PROTOTYPE STATE (Ticket 11: Activity feel-test prototype).
/// Holds in-memory ergonomic tuning parameters and live feel-test telemetry.
/// Not production code; discard or archive to a throwaway branch once settled.

enum PrototypeStage {
  countPlay('Count Play'),
  letterFind('Letter Find'),
  numberFind('Number Find');

  const PrototypeStage(this.label);
  final String label;
}

enum CountPlayLayout {
  topToBottom('Top → Bottom'),
  leftToRight('Left → Right');

  const CountPlayLayout(this.label);
  final String label;
}

enum FeelPreset {
  tight('Tight'),
  balanced('Balanced'),
  generous('Generous');

  const FeelPreset(this.label);
  final String label;
}

enum PrototypeLetterCase {
  uppercase('ABC'),
  pairs('Aa'),
  lowercase('abc');

  const PrototypeLetterCase(this.label);
  final String label;
}

enum TapWiggleStrength {
  subtle('Subtle', 16, 0.14),
  playful('Playful', 30, 0.22),
  bold('Bold', 46, 0.30);

  const TapWiggleStrength(this.label, this.hopDistance, this.tiltRadians);
  final String label;
  final double hopDistance;
  final double tiltRadians;
}

class PrototypeState extends ChangeNotifier {
  PrototypeState({AudioPort? audio}) : _audio = audio ?? const BundledAudioPort();

  final AudioPort _audio;

  PrototypeStage stage = PrototypeStage.countPlay;
  CountPlayLayout countPlayLayout = CountPlayLayout.topToBottom;
  FeelPreset activePreset = FeelPreset.balanced;
  PrototypeLetterCase letterCase = PrototypeLetterCase.uppercase;
  int numberRangeMax = 10;
  bool quietMode = false;
  bool windDown = false;
  bool showDebugGuides = false;

  // Count Play ergonomic parameters (virtual 1366x1024 coordinates).
  double snapMargin = 80;
  double propSize = 122;
  double gridGutter = 28;
  int springBackMs = 320;
  TapWiggleStrength tapWiggleStrength = TapWiggleStrength.playful;

  // Find Activity ergonomic parameters (virtual 1366x1024 coordinates).
  double tileSize = 260;
  double tileGutter = 64;
  int postVoiceDelayMs = 900;
  int bounceDebounceMs = 350;

  // Shared Flame hitbox padding.
  double hitboxPadding = 30;

  // Live surfaced state for feel evaluation.
  int promptNumberInRound = 1;
  int missCount = 0;
  int countedProps = 0;
  int targetCount = 5;
  String spokenCaption = '';
  bool isSpeaking = false;
  bool isCelebrationLocked = false;
  String lastEvent = 'Ready';

  // Command hooks wired by the active Flame game.
  VoidCallback? onReplayPrompt;
  VoidCallback? onJumpToPromptFive;
  VoidCallback? onTriggerIdleNudge;
  void Function(int target)? onJumpCountTarget;

  Timer? _speechTimer;
  int _speechGeneration = 0;

  void setStage(PrototypeStage next) {
    if (stage == next) return;
    stopSpeech();
    stage = next;
    promptNumberInRound = 1;
    missCount = 0;
    countedProps = 0;
    isCelebrationLocked = false;
    lastEvent = 'Switched to ${next.label}';
    notifyListeners();
  }

  void applyPreset(FeelPreset preset) {
    activePreset = preset;
    switch (preset) {
      case FeelPreset.tight:
        snapMargin = 40;
        propSize = 106;
        gridGutter = 20;
        springBackMs = 220;
        tapWiggleStrength = TapWiggleStrength.subtle;
        tileSize = 230;
        tileGutter = 44;
        postVoiceDelayMs = 650;
        bounceDebounceMs = 240;
        hitboxPadding = 18;
      case FeelPreset.balanced:
        snapMargin = 80;
        propSize = 122;
        gridGutter = 28;
        springBackMs = 320;
        tapWiggleStrength = TapWiggleStrength.playful;
        tileSize = 260;
        tileGutter = 64;
        postVoiceDelayMs = 900;
        bounceDebounceMs = 350;
        hitboxPadding = 30;
      case FeelPreset.generous:
        snapMargin = 124;
        propSize = 136;
        gridGutter = 36;
        springBackMs = 440;
        tapWiggleStrength = TapWiggleStrength.bold;
        tileSize = 284;
        tileGutter = 76;
        postVoiceDelayMs = 1150;
        bounceDebounceMs = 440;
        hitboxPadding = 42;
    }
    lastEvent = 'Applied ${preset.label} preset';
    notifyListeners();
  }

  void setCountPlayLayout(CountPlayLayout value) {
    if (countPlayLayout == value) return;
    countPlayLayout = value;
    lastEvent = 'Layout: ${value.label}';
    notifyListeners();
  }

  void setLetterCase(PrototypeLetterCase value) {
    if (letterCase == value) return;
    letterCase = value;
    lastEvent = 'Letter Case: ${value.label}';
    notifyListeners();
  }

  void setNumberRangeMax(int max) {
    if (numberRangeMax == max) return;
    numberRangeMax = max;
    lastEvent = 'Number Range: 1–$max';
    notifyListeners();
  }

  void setQuietMode(bool value) {
    if (quietMode == value) return;
    quietMode = value;
    lastEvent = value ? 'Quiet Mode ON (~65%)' : 'Quiet Mode OFF';
    notifyListeners();
  }

  void setWindDown(bool value) {
    if (windDown == value) return;
    windDown = value;
    if (value) {
      stopSpeech();
      playSfx(SoundCue.windDownChime, baseVolume: 0.7);
      lastEvent = 'Wind-Down sleep stage active';
    } else {
      lastEvent = 'Woke up — fresh Prompt';
    }
    notifyListeners();
  }

  void setShowDebugGuides(bool value) {
    if (showDebugGuides == value) return;
    showDebugGuides = value;
    notifyListeners();
  }

  void updateTuning(VoidCallback mutate, {String? event}) {
    mutate();
    if (event != null) {
      lastEvent = event;
    }
    notifyListeners();
  }

  void updateTelemetry({
    int? promptNumberInRound,
    int? missCount,
    int? countedProps,
    int? targetCount,
    bool? isCelebrationLocked,
    String? lastEvent,
  }) {
    if (promptNumberInRound != null) {
      this.promptNumberInRound = promptNumberInRound;
    }
    if (missCount != null) this.missCount = missCount;
    if (countedProps != null) this.countedProps = countedProps;
    if (targetCount != null) this.targetCount = targetCount;
    if (isCelebrationLocked != null) {
      this.isCelebrationLocked = isCelebrationLocked;
    }
    if (lastEvent != null) this.lastEvent = lastEvent;
    notifyListeners();
  }

  /// Simulates single-channel interruptible spoken audio with clean cutover.
  void speak(
    String line, {
    required Duration duration,
    VoidCallback? onComplete,
  }) {
    _speechTimer?.cancel();
    final generation = ++_speechGeneration;
    spokenCaption = line;
    isSpeaking = true;
    notifyListeners();

    _speechTimer = Timer(duration, () {
      if (generation != _speechGeneration) return;
      isSpeaking = false;
      notifyListeners();
      onComplete?.call();
    });
  }

  void stopSpeech() {
    _speechTimer?.cancel();
    _speechGeneration++;
    isSpeaking = false;
    spokenCaption = '';
    notifyListeners();
  }

  void playSfx(SoundCue cue, {double baseVolume = 0.85}) {
    final volume = baseVolume * (quietMode ? 0.65 : 1.0);
    _audio.play(cue, volume: volume);
  }

  @override
  void dispose() {
    _speechTimer?.cancel();
    super.dispose();
  }
}
