# Offline iOS spoken audio options for Flutter (TTS vs bundled clips)

Type: research
Status: resolved

## Question

Investigate offline-only spoken voice options on iPadOS for a Flutter app with zero network permissions:

1. **On-device iPadOS TTS (`AVSpeechSynthesizer` / Flutter TTS plugins):** Which English voices are guaranteed pre-installed offline on iPadOS without user downloads? What is the latency, voice quality, and reliability when pronouncing isolated single-letter **phonics sounds** (e.g., `/b/`, `/s/`, `/m/`) versus letter names and numbers? Are there iPadOS audio-session conflicts with Flame / sound effects?
2. **Bundled pre-recorded audio clips:** What clip inventory, audio format (AAC/M4A vs. WAV/OGG), and approximate bundle size would cover A–Z letter names, A–Z phonics sounds, numbers 1–10, and short prompt templates? How cleanly does local playback integrate with Playbox's existing `AudioPort` (`lib/ports/audio_port.dart`) and Flutter's offline asset pipeline?
3. **Local Parent Voice recording (for comparison):** What iPadOS permissions (`NSMicrophoneUsageDescription`), Flutter packages, and local storage implications apply if v2 pulls in v1's deferred Parent Voice Recorder?

## Answer

Full primary-source findings saved in [ios-offline-spoken-audio.md](../research/ios-offline-spoken-audio.md).

### Summary

1. **On-device iPadOS TTS (`AVSpeechSynthesizer` / `flutter_tts` `4.2.5`):** Runs offline, but only `AVSpeechSynthesisVoiceQuality.default` (compact, flatter) voices are guaranteed without manual user downloads. Letter names and numbers work via plain text, while isolated phonics sounds (`/b/`, `/s/`, `/m/`) are unreliable: native SSML requires iOS 16+ (Playbox targets iOS 15.0) and `flutter_tts` does not expose iOS IPA/SSML controls. Exact phonics pronunciation and latency on compact voices remain unconfirmed without on-device testing. Sharing `AVAudioSession` with Flame SFX also requires careful category coordination.
2. **Bundled pre-recorded clips:** Covering A–Z letter names, A–Z phonics, 1–10, and ~15–30 short prompts/affirmations (~77–92 clips) is estimated at **~0.7–1.1 MB** as **64 kbps mono AAC-LC (`.m4a`)** (never `.ogg`, which iOS `AVFoundation` does not natively decode). `flame_audio` (`^2.12.2`) + `audioplayers` (`^6.8.1`) support overlapping SFX (`AudioPool`), bundled assets (`AssetSource`), and local files (`DeviceFileSource`) on one shared audio session. Spoken speech should sit behind a dedicated single-channel interruptible port (stop/replace on rapid tap + sequential clip queuing) alongside `AudioPort`, routed through `ParentSettingsController`.
3. **Local Parent Voice recording:** Works cleanly as an optional local `.m4a` override layer using `record` (`^7.2.0`) + `path_provider` (`^2.1.6`) (~0.8–1.5 MB on disk), but requires `NSMicrophoneUsageDescription` in `ios/Runner/Info.plist`, explicit `AVAudioSession` `.playAndRecord` handoff, and heightened Kids Category privacy scrutiny (Guidelines 1.3 / 5.1.4) if shipped—so omit the mic plist key unless Parent Voice is included.
