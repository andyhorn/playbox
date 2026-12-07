# Offline iPadOS Spoken Audio Options for Flutter (Playbox v2)

Research for [ticket 04](../issues/04-ios-offline-tts-vs-bundled-audio-research.md): offline-only spoken voice options on iPadOS for a zero-network Flutter + Flame app targeting a 3-year-old (letters A–Z, phonics sounds, numbers 1–10, and short prompts).

**Playbox baseline checked in repo:**
- Flutter `3.47.8` (`.fvmrc`), Dart SDK `^3.13.7`, `flame: ^1.38.2`, `shared_preferences: ^2.5.6`, no audio or file-path packages yet (`pubspec.yaml`).
- iOS deployment target: `IPHONEOS_DEPLOYMENT_TARGET = 15.0` (`ios/Runner.xcodeproj/project.pbxproj`).
- `ios/Runner/Info.plist` currently declares no privacy usage descriptions (no `NSMicrophoneUsageDescription`) and no `UIBackgroundModes`.
- Existing audio abstraction: `AudioPort` + `SilentAudioPort` (`lib/ports/audio_port.dart`) wrapped by `RoutedAudioPort` (`lib/ports/routed_audio_port.dart`) for Master Volume scaling and Quiet Mode filtering of `SoundIntensity.loudAlert`.

---

## Executive Comparison

| Criterion | 1. On-Device iPadOS TTS (`AVSpeechSynthesizer` / `flutter_tts`) | 2. Bundled Pre-Recorded Audio Clips (`.m4a` AAC-LC) | 3. Local Parent Voice Recording (`record` + `path_provider`) |
| --- | --- | --- | --- |
| **Offline reliability** | Runs 100% on-device; only `.default` compact voices are guaranteed without user downloads | 100% self-contained in Flutter `AssetBundle`; identical on every iPad | 100% offline local files in app storage; falls back to bundled clips if unrecorded |
| **Isolated phonics (`/b/`, `/s/`, `/m/`)** | High risk: plain text reads letter names; IPA/SSML have voice/OS caveats and are not exposed by `flutter_tts` | Exact, studio/human-controlled pronunciation for every phoneme | Warm and familiar, but depends on parent pronouncing crisp, schwa-free phonics |
| **Audio session complexity** | Moderate: must coordinate `usesApplicationAudioSession` / `setSharedInstance(true)` with Flame/SFX | Low: single shared audio engine (`audioplayers`/`flame_audio`) and one `AVAudioSession` config | Higher: switches to `.playAndRecord` (needs `defaultToSpeaker` and session handoff back to playback) |
| **Permissions / Kids privacy** | None | None | Requires `NSMicrophoneUsageDescription` + runtime mic permission; triggers App Store Kids Category privacy review if published |
| **Bundle / storage footprint** | ~0 MB app bundle | ~0.7–1.1 MB (64 kbps mono `.m4a`, 77–92 clips) | ~0.7–1.5 MB on device storage if parent records full set |

**Bottom line for Playbox v2:** Bundled pre-recorded **mono AAC-LC (`.m4a`)** clips are the lowest-risk, highest-quality foundation for age-3 phonics, letter names, numbers, and prompts (~1 MB total, zero permissions, deterministic pronunciation). On-device TTS is poorly suited for isolated single-letter phonics sounds without unverified workarounds and custom native bridging. Parent Voice recording fits cleanly as an **optional, additive override layer** behind the Parent Gate rather than the primary voice dependency.

---

## 1. On-Device iPadOS TTS (`AVSpeechSynthesizer` / Flutter TTS Plugins)

### 1.1 Pre-Installed Offline Voices on iPadOS
- `AVSpeechSynthesizer` synthesizes speech locally on-device with no network requirement ([Apple AVSpeechSynthesizer](https://developer.apple.com/documentation/avfaudio/avspeechsynthesizer)).
- Apple defines three quality tiers in `AVSpeechSynthesisVoiceQuality` ([Apple AVSpeechSynthesisVoiceQuality](https://developer.apple.com/documentation/avfaudio/avspeechsynthesisvoicequality)):
  - **`.default`**: Compact voice available on the device by default without downloads.
  - **`.enhanced`**: Higher-fidelity voice that **must be downloaded** (typically via *Settings > Accessibility > Spoken Content / Voices*).
  - **`.premium`**: Top-tier neural voice that **must be downloaded**.
- **Guaranteed English voices:** Apple's primary documentation does **not** guarantee a fixed list of specific English voice names/identifiers across all iPadOS versions and regions. Apps are expected to query `AVSpeechSynthesisVoice.speechVoices()` or initialize via BCP 47 locale (`AVSpeechSynthesisVoice(language: "en-US")`) ([Apple AVSpeechSynthesisVoice](https://developer.apple.com/documentation/avfaudio/avspeechsynthesisvoice)). Without user downloads, a zero-network iPad can only be assumed to have `.default` (compact) English voice(s) installed.

### 1.2 Latency, Voice Quality, and Isolated Phonics Reliability
- **Voice quality:** Guaranteed offline `.default` voices are Apple's compact concatenative/basic voices, which sound noticeably flatter and more robotic than `.enhanced`/`.premium` voices or human speech.
- **Latency:** Apple's primary documentation does **not** publish millisecond onset latency figures for `AVSpeechSynthesizer`. Cold-start vs. warm utterance latency on target iPad hardware is **unconfirmed without on-device benchmarking**.
- **Letter names & numbers vs. isolated single-letter phonics (`/b/`, `/s/`, `/m/`):**
  - Passing `"1"`–`"10"` or `"A"`–`"Z"` to `AVSpeechUtterance(string:)` reads number words and letter names normally.
  - Passing isolated single letters or ad-hoc phonetic spellings (e.g., `"b"`, `"buh"`, `"sss"`) does **not** reliably produce clean, schwa-free early-literacy phonics sounds.
  - Apple provides two native phonetic mechanisms on `AVSpeechUtterance` ([Apple AVSpeechUtterance](https://developer.apple.com/documentation/avfaudio/avspeechutterance)):
    1. **`AVSpeechSynthesisIPANotationAttribute`** on `NSAttributedString` via `init(attributedString:)` ([Apple AVSpeechSynthesisIPANotationAttribute](https://developer.apple.com/documentation/avfaudio/avspeechsynthesisipanotationattribute)). However, phonetic attribute handling depends on the underlying voice/engine, and Apple's docs do not guarantee consistent rendering of isolated consonant phonemes across compact voices.
    2. **`init?(ssmlRepresentation:)`** supporting SSML markup (`<speak>`, `<break>`, `<phoneme>`, `<prosody>`) ([Apple init(ssmlRepresentation:)](https://developer.apple.com/documentation/avfaudio/avspeechutterance/init(ssmlrepresentation:))). Two constraints apply directly to Playbox:
       - **Requires iOS/iPadOS 16.0+**, whereas Playbox currently targets **iOS 15.0** (`ios/Runner.xcodeproj/project.pbxproj`).
       - Utterance-level `rate` and `pitchMultiplier` properties are ignored on SSML-initialized utterances and must be encoded inside SSML tags.
  - **Flutter plugin gap (`flutter_tts`):** The standard Flutter plugin (`flutter_tts`, latest stable `4.2.5`, min iOS 11.0+ on [pub.dev/packages/flutter_tts](https://pub.dev/packages/flutter_tts)) exposes `speak()`, `stop()`, `getVoices`, `setVoice()`, `setLanguage()`, `setSpeechRate()`, `setPitch()`, `setVolume()`, and iOS audio session hooks, but does **not** provide a cross-platform or dedicated iOS API for `AVSpeechSynthesisIPANotationAttribute` or `init?(ssmlRepresentation:)`. Using IPA or SSML on iPadOS would require a custom Swift platform channel.
  - **Unconfirmed:** Actual intelligibility of all 26 English single-letter phonics sounds via native IPA/SSML on iPadOS `.default` compact voices is **unconfirmed without physical iPad testing**.

### 1.3 iPadOS `AVAudioSession` Conflicts with Flame / SFX
- `AVSpeechSynthesizer.usesApplicationAudioSession` (iOS 13.0+, default `true`) controls whether TTS shares the app's `AVAudioSession` or creates a private session ([Apple usesApplicationAudioSession](https://developer.apple.com/documentation/avfaudio/avspeechsynthesizer/usesapplicationaudiosession)).
- In `flutter_tts`, iOS requires calling `setSharedInstance(true)` and `setIosAudioCategory(...)` (mapping to `AVAudioSession.Category`, `CategoryOptions`, and `Mode`) to avoid overriding or colliding with other audio players ([pub.dev/packages/flutter_tts](https://pub.dev/packages/flutter_tts)).
- **Conflict surface with `flame_audio` / `audioplayers`:** Both `flutter_tts` and `audioplayers` mutate the process-wide `AVAudioSession.sharedInstance()`. If `audioplayers` configures one category (e.g., `.ambient`) and `flutter_tts` sets another (e.g., `.playback` without `.mixWithOthers`, or `.duckOthers`), speech can unexpectedly interrupt Flame SFX, change Silent Mode behavior, or stall playback. Avoiding conflicts requires configuring one consistent `AVAudioSession` category/options policy across both plugins (or managing the session natively).
- **Silent Mode nuance (`AVAudioSession.Category`):**
  - `.ambient` and `.soloAmbient` are **silenced** by iPadOS Silent Mode (Control Center bell) and screen lock ([Apple AVAudioSession.Category](https://developer.apple.com/documentation/avfaudio/avaudiosession/category)).
  - `.playback` **ignores** Silent Mode (useful when a toddler's iPad has Silent Mode enabled, while still honoring Playbox's Master Volume and Quiet Mode).

---

## 2. Bundled Pre-Recorded Audio Clips

### 2.1 Clip Inventory & Approximate Bundle Size

Representative v2 inventory for English A–Z + numbers 1–10 + modular prompts:

| Category | Clip Count | Typical Duration / Clip | Total Audio Duration |
| --- | ---: | ---: | ---: |
| A–Z letter names (`"A"` … `"Z"`) | 26 | ~0.75 s | ~19.5 s |
| A–Z single-letter phonics (`/æ/`, `/b/`, …) | 26 | ~0.60 s | ~15.6 s |
| Numbers 1–10 (`"one"` … `"ten"`) | 10 | ~0.75 s | ~7.5 s |
| Short prompt templates & warm affirmations (`"Find..."`, `"Tap..."`, `"Let's count!"`, `"Nice try!"`, `"Yay!"`, etc.) | 15–30 | ~1.50 s | ~22.5–45.0 s |
| **Total baseline** | **77–92 clips** | — | **~65–88 s (~75 s mid)** |

*(Optional expansion: 26 anchor-word clips like `"A is for apple"` at ~1.5 s each would add ~39 s — roughly +0.35–0.5 MB in 64 kbps `.m4a`.)*

### 2.2 Audio Format Comparison on iPadOS

Core Audio / `AVFoundation` (`AVAudioPlayer` and `AVPlayer`) natively decode AAC (`.m4a`, `.aac`, `.caf`), LPCM (`.wav`, `.aiff`, `.caf`), and MP3, but **do not natively support Ogg Vorbis (`.ogg`)** ([Apple AVAudioPlayer](https://developer.apple.com/documentation/avfaudio/avaudioplayer); `audioplayers` relies on native iOS `AVPlayer` decoders and fails on `.ogg` on iOS).

Calculated footprint for **65–90 seconds** of mono spoken voice across **77–92 files** (exact payload `bitrate / 8 × seconds`, plus estimated container overhead; actual rendered sizes are **unconfirmed** until assets are recorded and encoded):

| Format | Native iPadOS Support | Effective Bitrate | Estimated Total Bundle Size (77–92 clips) | Trade-Offs |
| --- | --- | --- | --- | --- |
| **AAC-LC in `.m4a` (mono, 64 kbps)** | Yes (hardware-accelerated) | 8 KB/s + ~1.5–4 KB/file M4A header | **~0.7–1.1 MB** | Best default: transparent speech quality, tiny bundle, plays cleanly on iOS/macOS/Android |
| **AAC-LC in `.m4a` (mono, 96 kbps)** | Yes (hardware-accelerated) | 12 KB/s + ~1.5–4 KB/file M4A header | **~0.95–1.45 MB** | Extra headroom if subtle fricatives (`/f/`, `/s/`, `/th/`) need higher bitrate |
| **PCM `.wav` (mono, 16-bit, 22.05 kHz)** | Yes (uncompressed) | 44.1 KB/s (+44 B/file) | **~2.9–4.0 MB** | Zero decode latency; good for tiny UI clicks/SFX, unnecessarily large for 80+ voice clips |
| **PCM `.wav` (mono, 16-bit, 44.1 kHz)** | Yes (uncompressed) | 88.2 KB/s (+44 B/file) | **~5.7–7.9 MB** | Studio master format; overkill for bundled speech |
| **OGG Vorbis (`.ogg`)** | **No** | ~64 kbps | N/A on native iOS | **Do not use** — unsupported by Apple Core Audio/`AVPlayer`; would require shipping a native decoder |

**Recommendation:** Author masters as 44.1 kHz / 16-bit mono WAV in source control (or an asset pipeline) and bundle **mono AAC-LC `.m4a` (64–96 kbps)** for spoken clips (and `.wav` or `.m4a` for short SFX).

### 2.3 Flutter Asset Pipeline & Playback Packages

- **Flutter offline bundling:** Assets declared under `flutter: assets:` in `pubspec.yaml` are compiled directly into the app's offline `AssetBundle` ([Flutter Assets and Images](https://docs.flutter.dev/ui/assets/assets-and-images)).
  - **Subdirectory gotcha:** Declaring `- assets/audio/` does **not** include subdirectories; each subfolder (e.g., `assets/audio/sfx/`, `assets/audio/letters/`, `assets/audio/phonics/`, `assets/audio/numbers/`, `assets/audio/prompts/`) must be listed explicitly in `pubspec.yaml` ([Flutter Assets and Images](https://docs.flutter.dev/ui/assets/assets-and-images)).
- **Package options (all compatible with Playbox's iOS `15.0` target):**
  - **`flame_audio` (`^2.12.2`) + `audioplayers` (`^6.8.1`)** ([pub.dev/packages/flame_audio](https://pub.dev/packages/flame_audio), [pub.dev/packages/audioplayers](https://pub.dev/packages/audioplayers), [Flame Audio Docs](https://docs.flame-engine.org/latest/other_modules/flame_audio.html)):
    - `flame_audio` is a thin wrapper around `audioplayers` (default asset prefix `assets/audio/`), adding `FlameAudio.createPool(...)` (`AudioPool`) for overlapping low-latency SFX and `Bgm` for lifecycle-aware music.
    - Underlying `audioplayers` supports both **`AssetSource`** (bundled clips) and **`DeviceFileSource`** (local parent-recorded files if added later), plus global iOS session configuration via `AudioPlayer.global.setAudioContext(AudioContext(iOS: AudioContextIOS(...)))` (`setGlobalAudioContext` was replaced by `setAudioContext` in `audioplayers` 4.1+).
    - On iOS, `audioplayers` uses `AVPlayer` under the hood; preloading via `AudioCache` / `AudioPool` avoids first-play stutter.
  - **`just_audio` (`^0.10.6`) + `audio_session`** ([pub.dev/packages/just_audio](https://pub.dev/packages/just_audio), [pub.dev/packages/audio_session](https://pub.dev/packages/audio_session)):
    - Built on iOS `AVPlayer` (`AVURLAsset` / `AVPlayerItem`), supports `AudioSource.asset(...)`, local file URIs, and **gapless sequential playback** (`ConcatenatingAudioSource`) — useful if chaining multi-part prompts (`"Find"` + `"/b/"`) without noticeable pauses.
    - More oriented toward media/speech streams than overlapping game SFX pools; pairing `just_audio` for speech with `flame_audio`/`audioplayers` for SFX would require coordinating `AVAudioSession` between two audio plugins.

### 2.4 Integration with Playbox's `AudioPort` (`lib/ports/audio_port.dart`)

Current interface (`lib/ports/audio_port.dart`, `lib/ports/routed_audio_port.dart`):
- `AudioPort.play(SoundCue cue, {SoundIntensity intensity = SoundIntensity.standard, double volume = 1.0})` is synchronous, fire-and-forget, and keyed by the flat `SoundCue` enum (8 SFX entries).
- `RoutedAudioPort` already enforces `ParentSettingsController.masterVolume` and filters `SoundIntensity.loudAlert` under `quietMode`.

**Key architectural gaps when adding spoken audio:**
1. **Single-channel voice interruption (rapid-tap safety):** Unlike SFX (which can overlap via `AudioPool`), a 3-year-old rapidly tapping letters/numbers should interrupt the prior spoken clip rather than layering 4 voices at once. Spoken playback needs a dedicated single-voice player with `stop()` / replace semantics.
2. **Sequential prompt playback:** Composing `"Find the letter..."` + `"B"` requires sequencing clips (via completion callbacks/futures or a gapless queue), which `void play(...)` does not currently support.
3. **Port boundary:** Keep `AudioPort` focused on SFX (or back both ports with one shared `audioplayers` session), and introduce a focused `VoicePort` / `SpokenAudioPort` (e.g., `speak(VoiceCue cue)` / `speakSequence(List<VoiceCue> cues)` / `stop()`) that still routes through `ParentSettingsController` (`masterVolume` and Quiet Mode rules) and can cleanly resolve either a bundled `AssetSource` or a future local parent-recorded `DeviceFileSource`.

---

## 3. Local Parent Voice Recording (Comparison / Optional Future Layer)

If v2 pulls in v1's deferred Parent Voice Recorder (allowing a parent behind the Parent Gate to record custom clips for letters, numbers, or prompts):

### 3.1 iPadOS Permissions & Privacy Requirements
- **`Info.plist` key:** Must add `NSMicrophoneUsageDescription` with a plain-language explanation (e.g., explaining that the microphone is used only in Parent Corner to record local voice prompts stored on-device). Attempting to access the microphone without this key **immediately crashes** the app on iOS/iPadOS ([Apple NSMicrophoneUsageDescription](https://developer.apple.com/documentation/bundleresources/information-property-list/nsmicrophoneusagedescription)).
- **Runtime permission API:**
  - iOS 17.0+: `AVAudioApplication.requestRecordPermission(completionHandler:)` / `AVAudioApplication.recordPermission` ([Apple AVAudioApplication](https://developer.apple.com/documentation/avfaudio/avaudioapplication/requestrecordpermission(completionhandler:))).
  - iOS 15–16 (Playbox's current minimum is `15.0`): `AVAudioSession.sharedInstance().requestRecordPermission(_:)` (deprecated in iOS 17) ([Apple AVAudioSession.requestRecordPermission](https://developer.apple.com/documentation/avfaudio/avaudiosession/requestrecordpermission(_:))). Flutter's `record` plugin handles this version split internally via `hasPermission()`.
- **App Store / Kids Category review considerations:**
  - Under Apple App Store Review Guidelines **1.3 (Kids Category)** and **5.1.4 (Kids)** ([Apple App Store Review Guidelines](https://developer.apple.com/app-store/review/guidelines/#kids-category)), apps targeting children face heightened scrutiny for microphone permissions and audio data under COPPA/GDPR.
  - Because Playbox is strictly offline with zero network transmission and gates recording behind the Parent Gate, local-only recording avoids third-party data collection/sharing—**provided** the privacy policy and App Store Privacy Details accurately disclose on-device-only handling, and the app does not bundle `NSMicrophoneUsageDescription` unless recording is actually shipped. *(Note: This matters primarily for App Store distribution; private sideloaded/TestFlight family builds still require `NSMicrophoneUsageDescription` and runtime consent.)*

### 3.2 Flutter Packages & `AVAudioSession` Handoff
- **`record` (`^7.2.0`, min iOS `12.0+`)** ([pub.dev/packages/record](https://pub.dev/packages/record)):
  - Supports `AudioEncoder.aacLc` (`.m4a`, mono, e.g., 64–128 kbps — directly matching the bundled clip format) and `AudioEncoder.wav` / `pcm16bits`.
  - Exposes `IosRecordConfig` with:
    - `manageAudioSession` (default `true`): automatically switches `AVAudioSession` to `.playAndRecord`, activates it, and deactivates on stop.
    - `categoryOptions`: should include `IosAudioCategoryOption.defaultToSpeaker` (so preview playback routes to the speaker rather than receiver) and `mixWithOthers` as needed ([Apple defaultToSpeaker](https://developer.apple.com/documentation/avfaudio/avaudiosession/categoryoptions/defaulttospeaker)).
  - **Session handoff gotcha:** Because `record` mutates the shared `AVAudioSession` into `.playAndRecord` when `manageAudioSession: true`, returning from Parent Corner recording to Playbox activities requires re-applying the app's playback `AudioContextIOS` (or setting `manageAudioSession: false` and coordinating `AVAudioSession` explicitly) so SFX/voice playback does not stay stuck in a recording audio route/gain profile.

### 3.3 Local Storage Implications
- **Do not store audio in `shared_preferences`:** Keep `shared_preferences` only for lightweight flags/metadata (e.g., whether Parent Voice is enabled or which cue IDs have custom recordings).
- **`path_provider` (`^2.1.6`, min iOS `13.0+`)** ([pub.dev/packages/path_provider](https://pub.dev/packages/path_provider)):
  - **`getApplicationDocumentsDirectory()` (`Documents`)**: Intended by Apple for user-generated content that cannot be recreated by the app; backed up to iCloud/iTunes by default. Appropriate for parent voice recordings (which are irreplaceable user-created recordings).
  - **`getApplicationSupportDirectory()` (`Library/Application Support`)**: Hidden from the iOS Files app and backed up by default (can be excluded via `NSURLIsExcludedFromBackupKey` if desired). Also viable if Playbox prefers keeping recordings internal to the app rather than user-visible.
  - Avoid `getTemporaryDirectory()` (`tmp`) or `Caches`, which iPadOS may purge under storage pressure.
- **Storage footprint & UX scope:**
  - At 64–96 kbps mono AAC-LC (`.m4a`), a full set of ~80–90 parent-recorded clips uses only **~0.8–1.5 MB** on disk — negligible on iPadOS.
  - The real cost is **parent effort and UI complexity** (recording, trimming/silence handling, previewing, re-recording, deleting/resetting individual clips, and graceful per-clip fallback to bundled audio when only a subset is recorded).

---

## Primary Sources Cited

- **Apple Developer Documentation (AVFAudio / Bundle Resources / Guidelines):**
  - `AVSpeechSynthesizer`: https://developer.apple.com/documentation/avfaudio/avspeechsynthesizer
  - `AVSpeechSynthesizer.usesApplicationAudioSession`: https://developer.apple.com/documentation/avfaudio/avspeechsynthesizer/usesapplicationaudiosession
  - `AVSpeechSynthesisVoice`: https://developer.apple.com/documentation/avfaudio/avspeechsynthesisvoice
  - `AVSpeechSynthesisVoiceQuality`: https://developer.apple.com/documentation/avfaudio/avspeechsynthesisvoicequality
  - `AVSpeechUtterance`: https://developer.apple.com/documentation/avfaudio/avspeechutterance
  - `AVSpeechUtterance.init(ssmlRepresentation:)`: https://developer.apple.com/documentation/avfaudio/avspeechutterance/init(ssmlrepresentation:)
  - `AVSpeechSynthesisIPANotationAttribute`: https://developer.apple.com/documentation/avfaudio/avspeechsynthesisipanotationattribute
  - `AVAudioPlayer`: https://developer.apple.com/documentation/avfaudio/avaudioplayer
  - `AVAudioSession.Category`: https://developer.apple.com/documentation/avfaudio/avaudiosession/category
  - `AVAudioSession.CategoryOptions.defaultToSpeaker`: https://developer.apple.com/documentation/avfaudio/avaudiosession/categoryoptions/defaulttospeaker
  - `AVAudioApplication.requestRecordPermission(completionHandler:)`: https://developer.apple.com/documentation/avfaudio/avaudioapplication/requestrecordpermission(completionhandler:)
  - `AVAudioSession.requestRecordPermission(_:)`: https://developer.apple.com/documentation/avfaudio/avaudiosession/requestrecordpermission(_:)
  - `NSMicrophoneUsageDescription`: https://developer.apple.com/documentation/bundleresources/information-property-list/nsmicrophoneusagedescription
  - App Store Review Guidelines (1.3 Kids Category): https://developer.apple.com/app-store/review/guidelines/#kids-category
- **Flutter, Flame, and pub.dev:**
  - Flutter Assets and Images: https://docs.flutter.dev/ui/assets/assets-and-images
  - Flame Audio documentation: https://docs.flame-engine.org/latest/other_modules/flame_audio.html
  - `flame_audio` (`2.12.2`): https://pub.dev/packages/flame_audio
  - `audioplayers` (`6.8.1`): https://pub.dev/packages/audioplayers
  - `just_audio` (`0.10.6`): https://pub.dev/packages/just_audio
  - `audio_session`: https://pub.dev/packages/audio_session
  - `flutter_tts` (`4.2.5`): https://pub.dev/packages/flutter_tts
  - `record` (`7.2.0`): https://pub.dev/packages/record
  - `path_provider` (`2.1.6`): https://pub.dev/packages/path_provider
- **Playbox Repository Files:**
  - `lib/ports/audio_port.dart`
  - `lib/ports/routed_audio_port.dart`
  - `pubspec.yaml`
  - `.fvmrc`
  - `ios/Runner/Info.plist`
  - `ios/Runner.xcodeproj/project.pbxproj`
