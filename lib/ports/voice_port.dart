/// Outcome of a single-channel spoken voice playback request.
enum VoicePlayResult {
  /// The spoken clip finished playing to the end.
  completed,

  /// Playback was cancelled by [VoicePort.stop] or interrupted by a newer clip.
  interrupted,

  /// The requested clip could not be played (e.g., missing asset or headless host).
  unavailable,
}

/// Short warm counting affirmations spoken after completing a Count Play target.
enum CountingAffirmation {
  /// "Yay! You counted them all!"
  yayCountedAll('yay_counted_all'),

  /// "Awesome counting!"
  awesomeCounting('awesome_counting'),

  /// "Great job!"
  greatJob('great_job');

  const CountingAffirmation(this.fileSlug);

  /// Filename slug used under `assets/audio/voice/counting/`.
  final String fileSlug;
}

/// Canonical spoken voice cues for Letters & Numbers Activities.
sealed class VoiceCue {
  const VoiceCue();

  /// Bundled offline `.m4a` asset path for this spoken cue.
  String get bundledAssetPath;

  static const List<String> _alphabet = [
    'A', 'B', 'C', 'D', 'E', 'F', 'G', 'H', 'I', 'J', 'K', 'L', 'M',
    'N', 'O', 'P', 'Q', 'R', 'S', 'T', 'U', 'V', 'W', 'X', 'Y', 'Z',
  ];

  /// Complete v2 spoken voice catalog (111 clips).
  static final List<VoiceCue> allCues = List.unmodifiable([
    for (final letter in _alphabet) LetterNamePromptCue(letter),
    for (final letter in _alphabet) LetterPhonicsPromptCue(letter),
    for (final letter in _alphabet) LetterReinforcementCue(letter),
    for (var n = 1; n <= 10; n++) NumberFindPromptCue(n),
    for (var n = 1; n <= 10; n++) CountPlayPromptCue(n),
    for (var n = 1; n <= 10; n++) CountNumberCue(n),
    for (final affirmation in CountingAffirmation.values)
      CountAffirmationCue(affirmation),
  ]);
}

String _normalizeLetter(String letter) {
  final upper = letter.toUpperCase();
  if (upper.length != 1 ||
      upper.codeUnitAt(0) < 65 ||
      upper.codeUnitAt(0) > 90) {
    throw ArgumentError.value(letter, 'letter', 'Must be a single A-Z letter');
  }
  return upper;
}

int _validateNumber(int number) {
  if (number < 1 || number > 10) {
    throw ArgumentError.value(number, 'number', 'Must be between 1 and 10');
  }
  return number;
}

/// Spoken Letter Find prompt by letter name ("Find A!" … "Find Z!").
final class LetterNamePromptCue extends VoiceCue {
  const LetterNamePromptCue(this.letter);

  /// Target letter (`A`–`Z`, case-insensitive).
  final String letter;

  String get normalizedLetter => _normalizeLetter(letter);

  @override
  String get bundledAssetPath =>
      'assets/audio/voice/letters/find_name_${normalizedLetter.toLowerCase()}.m4a';

  @override
  bool operator ==(Object other) =>
      other is LetterNamePromptCue &&
      other.normalizedLetter == normalizedLetter;

  @override
  int get hashCode => Object.hash(LetterNamePromptCue, normalizedLetter);

  @override
  String toString() => 'LetterNamePromptCue($normalizedLetter)';
}

/// Spoken Letter Find prompt by US phonics sound ("Find /æ/!" … "Find /z/!").
final class LetterPhonicsPromptCue extends VoiceCue {
  const LetterPhonicsPromptCue(this.letter);

  /// Target letter (`A`–`Z`, case-insensitive).
  final String letter;

  String get normalizedLetter => _normalizeLetter(letter);

  @override
  String get bundledAssetPath =>
      'assets/audio/voice/letters/find_phonics_${normalizedLetter.toLowerCase()}.m4a';

  @override
  bool operator ==(Object other) =>
      other is LetterPhonicsPromptCue &&
      other.normalizedLetter == normalizedLetter;

  @override
  int get hashCode => Object.hash(LetterPhonicsPromptCue, normalizedLetter);

  @override
  String toString() => 'LetterPhonicsPromptCue($normalizedLetter)';
}

/// Spoken Letter Find reinforcement ("A! A says /æ/ — Apple!").
final class LetterReinforcementCue extends VoiceCue {
  const LetterReinforcementCue(this.letter);

  /// Target letter (`A`–`Z`, case-insensitive).
  final String letter;

  String get normalizedLetter => _normalizeLetter(letter);

  @override
  String get bundledAssetPath =>
      'assets/audio/voice/letters/reinforce_${normalizedLetter.toLowerCase()}.m4a';

  @override
  bool operator ==(Object other) =>
      other is LetterReinforcementCue &&
      other.normalizedLetter == normalizedLetter;

  @override
  int get hashCode => Object.hash(LetterReinforcementCue, normalizedLetter);

  @override
  String toString() => 'LetterReinforcementCue($normalizedLetter)';
}

/// Spoken Number Find prompt ("Find 1!" … "Find 10!").
final class NumberFindPromptCue extends VoiceCue {
  const NumberFindPromptCue(this.number);

  /// Target numeral (`1`–`10`).
  final int number;

  int get validatedNumber => _validateNumber(number);

  @override
  String get bundledAssetPath =>
      'assets/audio/voice/numbers/find_$validatedNumber.m4a';

  @override
  bool operator ==(Object other) =>
      other is NumberFindPromptCue && other.validatedNumber == validatedNumber;

  @override
  int get hashCode => Object.hash(NumberFindPromptCue, validatedNumber);

  @override
  String toString() => 'NumberFindPromptCue($validatedNumber)';
}

/// Spoken Count Play prompt ("Let's count to 1!" … "Let's count to 10!").
final class CountPlayPromptCue extends VoiceCue {
  const CountPlayPromptCue(this.target);

  /// Target count (`1`–`10`).
  final int target;

  int get validatedTarget => _validateNumber(target);

  @override
  String get bundledAssetPath =>
      'assets/audio/voice/counting/prompt_$validatedTarget.m4a';

  @override
  bool operator ==(Object other) =>
      other is CountPlayPromptCue && other.validatedTarget == validatedTarget;

  @override
  int get hashCode => Object.hash(CountPlayPromptCue, validatedTarget);

  @override
  String toString() => 'CountPlayPromptCue($validatedTarget)';
}

/// Spoken atomic counting number ("1" … "10").
final class CountNumberCue extends VoiceCue {
  const CountNumberCue(this.number);

  /// Spoken numeral (`1`–`10`).
  final int number;

  int get validatedNumber => _validateNumber(number);

  @override
  String get bundledAssetPath =>
      'assets/audio/voice/counting/count_$validatedNumber.m4a';

  @override
  bool operator ==(Object other) =>
      other is CountNumberCue && other.validatedNumber == validatedNumber;

  @override
  int get hashCode => Object.hash(CountNumberCue, validatedNumber);

  @override
  String toString() => 'CountNumberCue($validatedNumber)';
}

/// Spoken warm counting affirmation after completing a Count Play target.
final class CountAffirmationCue extends VoiceCue {
  const CountAffirmationCue(this.affirmation);

  /// Affirmation variant.
  final CountingAffirmation affirmation;

  @override
  String get bundledAssetPath =>
      'assets/audio/voice/counting/affirm_${affirmation.fileSlug}.m4a';

  @override
  bool operator ==(Object other) =>
      other is CountAffirmationCue && other.affirmation == affirmation;

  @override
  int get hashCode => Object.hash(CountAffirmationCue, affirmation);

  @override
  String toString() => 'CountAffirmationCue($affirmation)';
}

/// Resolved audio source for a [VoiceCue], supporting bundled assets or local file overrides.
sealed class VoiceSource {
  const VoiceSource();
}

/// A bundled Flutter asset clip under `assets/audio/voice/`.
final class BundledVoiceAsset extends VoiceSource {
  const BundledVoiceAsset(this.assetPath);

  final String assetPath;

  @override
  bool operator ==(Object other) =>
      other is BundledVoiceAsset && other.assetPath == assetPath;

  @override
  int get hashCode => Object.hash(BundledVoiceAsset, assetPath);
}

/// A local filesystem audio clip (seam for future Parent Voice Recorder overrides).
final class LocalVoiceFile extends VoiceSource {
  const LocalVoiceFile(this.filePath);

  final String filePath;

  @override
  bool operator ==(Object other) =>
      other is LocalVoiceFile && other.filePath == filePath;

  @override
  int get hashCode => Object.hash(LocalVoiceFile, filePath);
}

/// Resolves a [VoiceCue] to either a bundled asset or a local file override.
abstract interface class VoiceSourceResolver {
  VoiceSource resolve(VoiceCue cue);
}

/// Default [VoiceSourceResolver] returning bundled offline voice assets.
class BundledVoiceSourceResolver implements VoiceSourceResolver {
  const BundledVoiceSourceResolver();

  @override
  VoiceSource resolve(VoiceCue cue) => BundledVoiceAsset(cue.bundledAssetPath);
}

/// Single-channel interruptible edge port for spoken Activity voice clips.
abstract interface class VoicePort {
  /// Speaks [cue], interrupting any currently playing clip on the voice channel.
  ///
  /// Resolves with [VoicePlayResult.completed] only if playback finishes
  /// uninterrupted, or [VoicePlayResult.interrupted] if cancelled or replaced.
  Future<VoicePlayResult> speak(VoiceCue cue);

  /// Immediately stops any in-flight voice clip, resolving its future as interrupted.
  Future<void> stop();

  /// Sets the playback volume (`0.0–1.0`), live-updating any active clip.
  Future<void> setVolume(double volume);
}

/// No-op [VoicePort] for tests and headless environments without voice audio.
class SilentVoicePort implements VoicePort {
  const SilentVoicePort();

  @override
  Future<VoicePlayResult> speak(VoiceCue cue) async =>
      VoicePlayResult.completed;

  @override
  Future<void> stop() async {}

  @override
  Future<void> setVolume(double volume) async {}
}
