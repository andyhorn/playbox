# 06 — Native Ambient Audio Engine, Tactile SFX & Warm Spoken Voices

Status: resolved
Blocked by: 02

## Goal
Upgrade Playbox's offline audio layer with cross-fading natural ambient soundscapes, subtle pitch variation, warm acoustic/Foley SFX, and ~25 warm spoken voice clips across all 5 destinations (plus a parent recording drop-in helper).

## Prerequisite (Parent-Generated Voice Clips)
Amended 2026-12-09: the spoken clips use the same generated voice the parent picked for the Move & Go prompts, not an Apple Premium/Enhanced macOS voice. The parent generates the takes with their own script outside this repo (not the Orpheus or Phonon takes from the 2026-12-08 session) and picks the keepers; the agent trims and normalizes them. Ask the parent for the takes before wiring the remaining clips.

## Scope
- Add persisted `ambientSoundscapesEnabled` (default `true`, key `ParentSettingsKeys.ambientSoundscapesEnabled`, never written on construction, setter no-op when unchanged) to `ParentSettingsController`, and an **Ambient Soundscapes** `SwitchListTile` (`ValueKey('ambientSoundscapesSwitch')`) in Parent Corner between Quiet Mode and Wind-Down. Moved here from ticket 02 on 2026-12-07.
- Build the native audio on `AVAudioEngine` (decided 2026-12-07), not per-call `AVAudioPlayer`. Leave room for preloaded `AVAudioPCMBuffer` note pools, so the Music Corner epic (`.scratch/playbox-music/issues/01-native-low-latency-note-engine.md`) extends this engine rather than replacing it.
- Extend `ios/Runner/AppDelegate.swift`, `AudioPort`, `RoutedAudioPort`, and `BundledAudioPort` with `playAmbient`, `stopAmbient`, smooth ~1.2s cross-fades, Quiet Mode auto-muting, Parent Corner toggle binding, and subtle pitch variation (`0.96–1.04`) on repeated SFX.
- Craft warm offline acoustic/Foley WAV replacements for SFX + 6 gentle looping ambient beds (Fire Station, Dig Site, Airplane Sky, Shape Sorter, Move & Go, Wind-Down lullaby).
- Wire ~25 warm spoken clips (5 destination greetings, 12 shape names, 3 gentle praise phrases, 4 Move & Go prompts) in the parent-picked generated voice (amended 2026-12-09: the 4 Move & Go prompts are already done, trimmed and normalized to 16-bit mono 22050 Hz; the remaining ~21 use the same voice), respecting Quiet Mode (50% volume) and suppressing entry greetings during Wind-Down.
- Add `tool/import_voices.sh` + phrase checklist so Mom/Dad can easily drop in and normalize custom family recordings anytime.

## Resolution
Merged to `main` in PR #27 (engine, ambient beds, spoken clips, import tooling) and PR #28 (Foley SFX, Move & Go praise), 2026-12-11. GitHub issue #4 closed by PR #28. Not verified on a device: playback, ambient cross-fades, interruption recovery, the Fire Station greeting over the siren. These moved to the checklist on issue #5.
