# 07 — Songs & Guided Play on Xylophone and Piano

Status: needs-triage
Blocked by: 04, 05

## Goal
Song Pictures above the xylophone and piano start a guided song. The tune plays once, then the next note glows and waits for the child.

## Scope
- **Song model:** pure Dart data with a `Song` id, a picture asset, and a list of note steps (with durations for the demo playback). Four songs: Twinkle Twinkle Little Star, Mary Had a Little Lamb, Hot Cross Buns, Row Row Row Your Boat. All are public domain and use C4–C5 white notes.
- **Song Pictures:** a row of four icon-only pictures (star, lamb, buns, boat) with semantics labels. This ticket owns their Warm Picture-Book illustrations, made and approved through the Phase 3 asset pipeline (`.scratch/playbox-phase-3-polish/spec.md` §2). They are hidden during Wind-Down.
- **Guided controller (ChangeNotifier, injected Clock and AudioPort):**
  - The demo plays the tune once at a gentle tempo, then guided mode begins.
  - The next note glows and pulses, reusing Move & Go's pulse-version pattern (`lib/controllers/move_and_go_controller.dart:267, 309-310`).
  - The correct note plays and advances.
  - A wrong note plays its own sound, with no buzz, and the glow stays put.
  - An idle re-pulse nudges, skipped in Quiet Mode and while Wind-Down is pending.
  - Optional: a tap on the instrument outside any target can trigger a hint bounce on the next note, like Shape Sorter's tap-to-hint (`lib/controllers/shape_sorter_controller.dart:355-379`).
  - Finishing gives a gentle celebration and returns to free play.
  - About 20 s idle returns to free play (timeout to confirm).
  - Wind-Down finishes the current phrase, then ends the song.
- Shared song data for both instruments.

## Acceptance
- Song data tests: every note is in range and on a white key, and each melody matches its reference note sequence.
- Controller tests: demo, advance on correct, no advance and no penalty on wrong, idle nudge gating, completion, idle timeout, Wind-Down.
- Widget tests: pictures start songs, the glow follows the song, and the free-play return.
