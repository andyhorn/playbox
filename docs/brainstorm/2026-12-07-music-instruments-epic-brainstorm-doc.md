---
date: 2026-12-07
topic: music-instruments-epic
---

# Music instruments epic: xylophone, piano and drums, with free play and guided songs

## What We're Building

This epic adds a **Music Corner** to Playbox. One new toy in the playroom Home Hub fades into a corner holding three big picture-instruments: a rainbow **xylophone** (8 bars), a chunky **piano** (8 white keys, C to C), and a **drum** set (3–4 drums and a cymbal). Each instrument opens in **free play**: every tap sounds instantly, and notes overlap cleanly.

A row of text-free **song pictures** sits above each instrument: a star for Twinkle Twinkle Little Star, a lamb for Mary Had a Little Lamb, buns for Hot Cross Buns, and a boat for Row Row Row Your Boat. Tapping a picture plays the song once, then guides the child through it. The next note glows and **waits for him**; tapping it plays the note and lights the next one, so the tune comes out at his own pace. On the drums, the glowing drum plays the next piece of the tune. Finishing a song, or holding still for a while, returns to free play.

## Why This Approach

**Home entry: one Music toy opening a music corner (chosen).** The Phase 3 playroom has exactly five hand-placed toy slots on a painted backdrop (`lib/ui/home_hub_view.dart:180-226`). Line 73 asserts that every world has a slot, and the 'playroom hit targets' test enforces non-overlapping targets down to 667×375. One new toy needs one new slot and some backdrop editing (see Open Questions), and leaves room to add instruments later. Rejected:
- **Three toys in the playroom:** needs a repaint and relayout, with tight targets.
- **One combined stage:** cramped instruments, and the guided songs would compete for space.

**Song pictures (chosen) instead of a separate guided toy or a parent setting.** Free play stays the default with zero setup, and a song is one tap away. The pictures match how the app already works: icon-only, no text.

**The song waits for the child (chosen) instead of playing at tempo.** A 3-year-old will miss notes against a fixed tempo. Waiting avoids any fail state, which follows the app-wide "zero error buzzers or fail states" constraint (`.scratch/playbox-phase-3-polish/spec.md:5`). It reuses existing guidance patterns:
- Move & Go's prompt-pulse counter and idle re-pulse (`lib/controllers/move_and_go_controller.dart:267, 309-310`, the idle nudge around 468-477);
- Shape Sorter's tap-to-hint and gentle hint pop (the hint behavior is around `lib/controllers/shape_sorter_controller.dart:355-379`; the hint duration and state are at 220 and 266-294).

A soft backing tune under each note was considered and deferred as extra audio work (YAGNI).

**Native low-latency note engine (chosen).** Today `AppDelegate.swift` builds a new `AVAudioPlayer` on every `play` call (lines 42-60), with no preloading and no pitch or rate control. That is fine for sound effects but likely laggy for notes. It is unmeasured; the first ticket measures it.

An `AVAudioEngine` with every note preloaded, behind a `playNote(instrument, note)` port method, gives instant overlapping notes. It is designed together with Phase 3 ticket 06, which also changes the native channel: ambient beds, cross-fades, and 0.96–1.04 pitch variation. The app ends up with one engine, not two. Rejected:
- **Reusing the current player:** lag risk.
- **A Flutter audio plugin:** a second audio path next to ticket 06's native one.

**Free sampled sounds (chosen).** Real recorded xylophone, piano and drum notes from CC0 or public-domain libraries sound warm and real, unlike synthesized tones. Rejected: synthesized notes sound toy-like; asking the user to supply files is extra work for them.

## Key Decisions

Items marked *(default, not asked)* are the agent's proposals and were not chosen by the user. Bullets that name a user answer record it. Smaller details inside them are the agent's elaborations for planning to confirm: the drum melody timbre, the finish celebration, the shared note data, bar and drum counts, the latency target, and the folder path.

- **Instruments:** xylophone, piano and drums. Bells / chimes were offered and not chosen.
- **Songs, all public domain:** Twinkle Twinkle Little Star, Mary Had a Little Lamb, Hot Cross Buns, and Row Row Row Your Boat. All four fit one octave, C4 to C5, with white notes only: Twinkle uses C–A, Mary uses C–G, Hot Cross Buns uses C–E, and Row Row uses C–C'. The xylophone and piano share each song's note data.
- **Song data *(default, not asked)*:** each song is pure Dart data (a list of note steps; the drums also get a drum mapping), unit-tested, with no audio files per song.
- **Guided mode:**
  - Tapping a song picture plays the whole tune once as a demo, then guides note by note.
  - The next note glows and pulses, and an idle re-pulse nudges after a pause. The re-pulse is skipped in Quiet Mode and when Wind-Down is pending, as in Move & Go.
  - A wrong key still plays its own note, with no buzz, and the glow stays where it is.
  - Finishing a song gives a gentle celebration, then free play.
  - No taps for a while also returns to free play.
- **Drums in guided mode:** the drum to hit glows, and each hit plays the next melody note in a music-box or xylophone timbre over the drum sound. The song advances one note per hit.
- **Audio engine:**
  - The epic's first ticket adds a native `AVAudioEngine` note player with preloaded buffers, plus an `AudioPort.playNote(Instrument, note)` method.
  - It goes through `RoutedAudioPort` for master volume and Quiet Mode, and through `ScreenScopedAudioPort` so the outgoing screen is muted.
  - Its first step is an on-device latency check; the target is under about 30 ms from tap to sound, to be confirmed on device.
  - It extends Phase 3 ticket 06's native work, so this epic is blocked by ticket 06.
- **Sound sources:** CC0 or public-domain samples, trimmed and normalized offline to the app's format (16-bit PCM mono 22050 Hz, matching the current WAVs). The user approves each source and its license before anything is bundled.
- **Quiet Mode *(default, not asked)*:** instruments stay playable. Cymbal crashes and other loud hits are softened rather than muted. This departs from today's Quiet Mode, which drops `loudAlert` cues entirely (`lib/ports/routed_audio_port.dart:24-26`; `GLOSSARY.md`: Quiet Mode "mutes loud alerts"), so note playback needs its own soften factor in place of the `loudAlert` intensity.
- **Wind-Down *(default, not asked)*:** it finishes the current song phrase, then dims. Notes still play, softer. Song pictures are hidden, so no new songs start. The same tap-yawn-chime behavior as the other destinations is not needed, because tapping an instrument is already gentle.
- **Ambient beds (from ticket 06) *(default, not asked)*:** ambient beds are off in the music corner and on the instruments, so they never clash with the notes.
- **Art *(default, not asked)*:** the Warm Picture-Book style from Phase 3: one Music toy for the playroom, the music corner backdrop, and the three instrument illustrations. The asset sources and approval follow the Phase 3 asset pipeline (`.scratch/playbox-phase-3-polish/spec.md` §2).
- **Glossary *(default, not asked)*:** add **Music Corner**: a new kind of Home Hub destination. It is a `WorldId` whose stage is a picker of Instruments, neither a World nor an Activity. Also add **Instrument** (a free-play musical stage, World-like, opened from the Music Corner) and **Song** (a guided, Activity-like note sequence started from a **Song Picture**). The playroom entry is named the **Music Toy**, which stretches the glossary's "Toy" (today an object inside a World). Planning either accepts that stretch on purpose or picks another word. "Card" is on the glossary's _Avoid_ list, so the doc says "song picture".
- **Sequencing:** the epic comes after Phase 3 merges, on its own branch, with its spec and tickets under `.scratch/playbox-music/`.

## Open Questions

- **Ticket 06 must be scoped around `AVAudioEngine` now.** Phase 3 ticket 06 is `Status: needs-info` and is waiting on a Premium voice download. If it ships its ambient and pitch work on per-call `AVAudioPlayer`, this epic would have to replace it, which is the "two engines" outcome this doc avoids. Action: before ticket 06 is built, amend it to put its native audio on `AVAudioEngine`, with the note-buffer API left room to extend.
- **Sample rate:** keep the app's 22050 Hz, or use 44.1 kHz for instrument quality? Decide in planning by comparing samples on the iPad.
- **Piano black keys:** show the 5 black keys as playable but never guided, or white keys only? White-only is simpler and every song fits; real-piano realism argues for black keys.
- **Drum mapping per song:** which drum glows on each note? Options: a fixed rule (low note → big drum, high note → small drum) or a hand-authored pattern per song.
- **Music Toy art and slot:** where does the sixth toy sit in the playroom (shelf or rug), and how much backdrop editing does that need? It has to pass the hit-target test at 667×375.
- **Music corner navigation:** the music corner is a picker screen inside a destination, a new pattern. Does the 0.8 s Home hold go back to the music corner or straight to the playroom? Recommendation: from an instrument, Home goes back to the music corner; from the corner, to the playroom.
- **Sample libraries and licenses:** candidate sources are to be researched in planning, for example Freesound CC0 and university instrument sample sets, with the license confirmed for each file.
- **Latency target and fallback:** if the native engine misses the latency target on the iPad, what is the fallback? Shorter attack samples, or a smaller buffer size.
- **Idle timeout:** how long without taps before a guided song gives up and returns to free play (around 20 s?).
- **Voice prompts:** should guided mode speak, for example "Let's play Twinkle Twinkle!"? That depends on ticket 06's warm-voice pipeline.
