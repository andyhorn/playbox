# Spoken voice sourcing and Parent Voice Recorder decision

Type: grilling
Status: resolved
Blocked by: 02, 04

## Question

Given the spoken utterances required by [Age-3 letters and numbers pedagogy and content scope](./02-pedagogy-and-content-scope.md) and the platform facts gathered in [Offline iOS spoken audio options for Flutter (TTS vs bundled clips)](./04-ios-offline-tts-vs-bundled-audio-research.md), how should Playbox v2 source spoken voice for **Activity** prompts, letter/number vocalizations, and feedback: bundled pre-recorded voice clips, on-device iPadOS TTS, pulling v1's deferred Parent Voice Recorder into v2, or a hybrid (such as bundled default clips with optional Parent Voice override later)? What changes are needed to `AudioPort` (`lib/ports/audio_port.dart`) to support voice cues cleanly alongside sound effects?


## Answer

### 1. Voice Sourcing & Parent Voice Scope
- **Bundled offline `.m4a` voice pack (no runtime iOS TTS):** Playbox v2 bundles pre-rendered **mono AAC-LC `.m4a` clips (64–96 kbps, loudness-normalized, silence-trimmed; never `.ogg`)** directly in Flutter's offline `AssetBundle`. Runtime iPadOS `AVSpeechSynthesizer` / `flutter_tts` is ruled out due to compact-only guaranteed offline voices and unreliable isolated phonics on iOS 15.0 (per [Offline iOS spoken audio options for Flutter (TTS vs bundled clips)](./04-ios-offline-tts-vs-bundled-audio-research.md)).
- **Open-weight TTS with isolated-phonics quality gate:** Generate the bundled default voice pack offline at asset-creation time using a **permissive-license open-weight TTS model**. Run an explicit audition + phoneme/IPA + waveform-trim pass over all **26 isolated standard-US primary phonics sounds**; if TTS phonics remain schwa-heavy or unnatural on iPad ear-check, fall back to a **single consistent human-recorded voice pack** (avoiding mismatched voice timbres inside multi-part reinforcements).
- **Parent Voice Recorder deferred beyond v2:** Keep v1's deferred in-app Parent Voice Recorder **out of scope for v2**. Do not add `NSMicrophoneUsageDescription` to `ios/Runner/Info.plist`, and do not pull in `record` or `path_provider` in v2. Design `VoicePort`'s asset-resolution seam so an optional local-file (`DeviceFileSource`) override layer can be plugged in later without refactoring **Activity** controllers.

### 2. Utterance Composition & Repo Asset Pipeline
- **Pre-rendered single-clip utterances + atomic counts:** Ship pre-rendered single-clip `.m4a` files for every recurring prompt and letter reinforcement, using **build-time splicing** of the 26 audited isolated phonics clips so every phonics sound is identical and natural with zero runtime inter-clip stitching lag:
  - 26 letter-name prompts (`"Find A!"` … `"Find Z!"`)
  - 26 letter-phonics prompts (`"Find /æ/!"` … `"Find /z/!"`, spliced from the audited phonics clips)
  - 26 letter reinforcements (`"A! A says /æ/ — Apple!"` … `"Z! Z says /z/ — Zebra!"`, spliced from the audited phonics clips)
  - 10 numeral recognition prompts (`"Find 1!"` … `"Find 10!"`)
  - 10 counting prompts (`"Let's count to 1!"` … `"Let's count to 10!"`)
  - 10 atomic number clips (`"1"` … `"10"`) for per-tap 1-to-1 counting increments, plus ~3–5 short warm counting affirmations
  - **Zero** wrong-tap corrective frames (per [Right and wrong feedback design for a 3-year-old](./03-right-wrong-feedback-for-age-3.md)) and **zero** extra Wind-Down voice clips (per [Quiet Mode and Wind-Down behavior inside Activities](./05-quiet-mode-and-wind-down-in-activities.md)).
  - Estimated runtime bundle: **~130–145 clips (~1.5–2.2 MB)** at 64–96 kbps mono `.m4a`.
- **Lossless WAV masters in git:** Check in **lossless `.wav` masters** (outside the Flutter runtime bundle, e.g., `assets_src/audio/voice/`) alongside the bundled `.m4a` clips under `assets/audio/voice/` (with every runtime subfolder declared explicitly in `pubspec.yaml`), so bitrate, loudness normalization, or trimming can be re-encoded without re-running TTS.

### 3. `AudioPort` / `VoicePort` Architecture & iPadOS Audio Session
- **Separate `VoicePort` alongside `AudioPort`:**
  - **`AudioPort` (`lib/ports/audio_port.dart`):** Remains focused on synchronous, overlapping, fire-and-forget SFX. Extend `SoundCue` with soft **Activity** SFX (`activityEntryChime`, `activityCorrectChime`, `activityWrongPlunk`, `activityCountPop`, all `SoundIntensity.standard`).
  - **`VoicePort` (new port in `lib/ports/`):** Dedicated single-channel, interruptible spoken-voice interface (`speak(VoiceCue)` returning/signaling completion vs. interruption/cancellation so [Right and wrong feedback design for a 3-year-old](./03-right-wrong-feedback-for-age-3.md)'s ~0.8–1.0s post-voice auto-advance timer never fires after an interruption, plus `stop()` and an optional sequence helper if needed for counting affirmations). Calling `speak(...)` immediately stops and replaces any active utterance for rapid-tap safety. Includes `SilentVoicePort` for unit/widget tests and a source-resolver seam ready for future local-file overrides.
- **Unified Quiet Mode (~65% calm profile) & Master Volume routing:**
  - Update `RoutedAudioPort` and add `RoutedVoicePort`, both reading `ParentSettingsController` with one shared volume policy: suppress `SoundIntensity.loudAlert` under **Quiet Mode**, and scale all remaining **World**/**Activity** SFX and **Activity** spoken voice by `masterVolume × (quietMode ? 0.65 : 1.0)` (per [Quiet Mode and Wind-Down behavior inside Activities](./05-quiet-mode-and-wind-down-in-activities.md)). `RoutedVoicePort` applies live volume updates immediately when `ParentSettingsController` changes.
- **Shared `audioplayers` / `flame_audio` backend (slot-ready for Worlds):**
  - Replace `SilentAudioPort` in `lib/main.dart` with one shared `audioplayers` (`^6.8.1`) / `flame_audio` (`^2.12.2`) playback backend powering both `VoicePort` and `AudioPort`. Ship real **Activity** voice clips and soft **Activity** SFX in v2, while keeping `AudioPort` slot-ready (graceful no-op fallback for any v1 **World** SFX cue whose audio file is not yet bundled).
- **iPadOS Silent Mode (`AVAudioSession.Category.ambient`):**
  - Configure the shared iOS audio context with **`AVAudioSession.Category.ambient`** so toggling iPadOS Silent Mode (Control Center bell) silences all Playbox SFX and **Activity** voice prompts (and respects screen lock while mixing cleanly with system audio).

### 4. Domain & Downstream Impact
- **Unblocks [Parent Corner controls and layout for Activities](./10-parent-corner-activity-controls.md):** With Parent Voice Recorder deferred, **Parent Corner** only needs to integrate the three confirmed **Activity** settings (Letter Case, Letter Prompt Mode, Number Range).
- **`GLOSSARY.md`:** No new terms required (Parent Voice Recorder stays out of v2 scope).
- **ADR:** Not needed — isolating spoken audio behind `VoicePort` keeps the voice source/backend reversible.

## Comments

- **2026-12-06 (User):** We can use open-weight TTS models to generate the bundled `.m4a` clips offline at asset-creation time.
- **Note to verify when working this ticket:** Open-weight TTS works well for letter names, numbers 1–10, and short prompts, and avoids voice-actor cost and runtime iOS TTS limits. Watch-out if [Age-3 letters and numbers pedagogy and content scope](./02-pedagogy-and-content-scope.md) includes **isolated single-letter phonics sounds**: neural TTS often adds a heavy "uh" schwa or speaks the letter name unless driven with phoneme/IPA input or auditioned and hand-tweaked/recorded for those ~26 clips. Also confirm license terms for whichever open-weight model/voice is selected if Playbox is ever distributed.
- **2026-12-06 (Update from resolved pedagogy):** [Age-3 letters and numbers pedagogy and content scope](./02-pedagogy-and-content-scope.md) is now resolved and **confirms** isolated standard-US primary phonics sounds (short vowels, hard C/G, Q=/kw/, X=/ks/) plus **26 anchor-word phrases** (e.g., `"Fire truck"`), bringing total voice clips to ~105–120 (~1.0–1.4 MB mono `.m4a`). The isolated-phonics TTS auditioning watch-out is active.
- **2026-12-06 (Update from resolved feedback):** [Right and wrong feedback design for a 3-year-old](./03-right-wrong-feedback-for-age-3.md) keeps wrong-tap speech strictly to repeating the existing target prompt (no `"That's <X>"`, `"Almost!"`, or `"Here is <X>"` corrective frames needed), confirms single-channel interruptible voice cutover, and calls for soft Activity SFX (warm ascending chime, woodblock/marimba plunk, and counting pop/chime).
- **2026-12-06 (Update from resolved Quiet Mode / Wind-Down):** [Quiet Mode and Wind-Down behavior inside Activities](./05-quiet-mode-and-wind-down-in-activities.md) makes **Quiet Mode** an app-wide calm profile (`RoutedAudioPort` + voice port must suppress `loudAlert` and apply a ~65% calm volume multiplier on top of `masterVolume` to all remaining World/Activity SFX and voice), and requires zero extra "Goodnight" spoken clips for **Wind-Down** (reusing existing `windDownYawn` / `windDownChime`).
- **2026-12-06 (Update from resolved lineup):** [Concrete v2 Activity lineup and interaction loops](./07-v2-activity-lineup-and-core-loops.md) adds a brief 5-prompt mini-round finale using one extra soft `SoundCue.activityRoundFinaleChime` (`SoundIntensity.standard`, attenuated in **Quiet Mode**), with zero additional spoken voice clips required.
