# 01 — Native Low-Latency Note Engine & Latency Check

Status: needs-triage
Blocked by: Phase 3 ticket 06 (`.scratch/playbox-phase-3-polish/issues/06-native-ambient-audio-tactile-sfx-and-warm-voices.md`)

## Goal
Give Playbox an instant, overlapping note player for instruments. Build it on the native `AVAudioEngine` that Phase 3 ticket 06 introduces (its scope was amended on 2026-12-07 to require it), so the app has one audio engine. If that amendment does not happen, this ticket adds the `AVAudioEngine` itself alongside ticket 06's player, and moves ticket 06's ambient beds onto it in a follow-up.

## Scope
- First, a measured spike. Play a preloaded note through `AVAudioEngine` on the iPad, measure tap-to-sound latency against today's per-call `AVAudioPlayer` path (`ios/Runner/AppDelegate.swift:42-60`), and record both numbers in this ticket. The target is under about 30 ms.
- Native side:
  - preload every instrument note into `AVAudioPCMBuffer`s through a `preloadInstrument` call, made when the Music Corner opens so notes are ready before any instrument does (ticket 04 wires the call);
  - give each instrument a pool of player nodes for polyphony (voice limit to be set by measurement);
  - add `playNote` and `preloadInstrument` methods on the `playbox/audio` channel.
- Dart side:
  - add an `Instrument` type, a `NoteId` type (a pitch for the xylophone and piano, a drum part for the drums, matching ticket 02's file names), and `AudioPort.playNote(Instrument, NoteId, {double volume})`, implemented in `BundledAudioPort`, `RoutedAudioPort`, `ScreenScopedAudioPort`, `SilentAudioPort` and test fakes;
  - `RoutedAudioPort` applies master volume plus a Quiet Mode soften factor for loud instrument hits, not a mute. Wind-Down softening is not applied here: the instrument stage passes a lower `volume` while Wind-Down is active (tickets 04-06);
  - keep the headless and test fallback (`MissingPluginException`) silent.
- Load note files using ticket 02's naming convention (`assets/audio/instruments/<instrument>/<note>.wav`).

## Acceptance
- The latency numbers are recorded, and the engine meets the target on the iPad, or a recorded fallback decision is made (shorter-attack samples or a smaller IO buffer).
- Port unit tests cover routing, the Quiet Mode soften factor, the screen-scope drop, and silent fallback.
- Ten rapid overlapping taps all sound, with no dropouts.
