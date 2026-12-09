# 06 — Native Ambient Audio Engine, Tactile SFX & Warm Spoken Voices

Status: needs-info
Blocked by: 02

## Goal
Upgrade Playbox's offline audio layer with cross-fading natural ambient soundscapes, subtle pitch variation, warm acoustic/Foley SFX, and ~25 warm spoken voice clips across all 5 destinations (plus a parent recording drop-in helper).

## Prerequisite (User Voice Download)
Before generating the ~25 spoken voice clips, confirm an Apple Premium/Enhanced macOS voice (e.g., *Zoe (Premium)* or *Ava (Premium)*) is downloaded via **System Settings → Accessibility → Spoken Content → System Voice → Manage Voices…**.

## Scope
- Add persisted `ambientSoundscapesEnabled` (default `true`, key `ParentSettingsKeys.ambientSoundscapesEnabled`, never written on construction, setter no-op when unchanged) to `ParentSettingsController`, and an **Ambient Soundscapes** `SwitchListTile` (`ValueKey('ambientSoundscapesSwitch')`) in Parent Corner between Quiet Mode and Wind-Down. Moved here from ticket 02 on 2026-12-07.
- Build the native audio on `AVAudioEngine` (decided 2026-12-07), not per-call `AVAudioPlayer`. Leave room for preloaded `AVAudioPCMBuffer` note pools, so the Music Corner epic (`.scratch/playbox-music/issues/01-native-low-latency-note-engine.md`) extends this engine rather than replacing it.
- Extend `ios/Runner/AppDelegate.swift`, `AudioPort`, `RoutedAudioPort`, and `BundledAudioPort` with `playAmbient`, `stopAmbient`, smooth ~1.2s cross-fades, Quiet Mode auto-muting, Parent Corner toggle binding, and subtle pitch variation (`0.96–1.04`) on repeated SFX.
- Craft warm offline acoustic/Foley WAV replacements for SFX + 6 gentle looping ambient beds (Fire Station, Dig Site, Airplane Sky, Shape Sorter, Move & Go, Wind-Down lullaby).
- Generate ~25 warm spoken clips (5 destination greetings, 12 shape names, 3 gentle praise phrases, 4 Move & Go prompts) using the downloaded Premium/Enhanced macOS voice (amended 2026-12-09: the 4 Move & Go prompts are already done as parent-picked generated voice clips, trimmed and normalized to 16-bit mono 22050 Hz; pick a voice for the remaining clips that matches them), respecting Quiet Mode (50% volume) and suppressing entry greetings during Wind-Down.
- Add `tool/import_voices.sh` + phrase checklist so Mom/Dad can easily drop in and normalize custom family recordings anytime.
