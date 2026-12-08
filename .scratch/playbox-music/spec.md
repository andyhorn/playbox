# Playbox Music Corner — Instruments with Free Play and Guided Songs Spec

**Status:** Draft (needs triage). Starts after Playbox Phase 3 merges.
**Target platform:** iPad landscape (`1366×1024` fixed virtual canvas), Flutter (FVM) + Flame.
**Constraints:** Ad-free, 100% offline, zero `Text` on child-facing surfaces, zero error buzzers or fail states. Preserve every existing destination, shell safety guarantee, and the Warm Picture-Book style from Phase 3.
**Source:** `docs/brainstorm/2026-12-07-music-instruments-epic-brainstorm-doc.md`

---

## 1. What we're building

The epic adds a **Music Corner** to the playroom Home Hub. One new **Music Toy** in the playroom opens a corner holding three big instruments:

| Instrument | Free play | Guided song |
|---|---|---|
| **Xylophone** | 8 rainbow bars, C4–C5. Every tap sounds instantly, and notes overlap. | The next bar glows and waits. |
| **Piano** | 8 chunky white keys, C4–C5. Black keys are an open question. | The next key glows and waits. |
| **Drums** | 3–4 drums and a cymbal. | The next drum glows. Each hit plays the next melody note over the drum sound. |

Each instrument opens in **free play**. A row of text-free **Song Pictures** sits above it:
- ⭐ Twinkle Twinkle Little Star;
- 🐑 Mary Had a Little Lamb;
- 🥖 Hot Cross Buns;
- ⛵ Row Row Row Your Boat.

Tapping a Song Picture plays the tune once, then guides the child through it note by note. The song **waits for the child**:
- A wrong note still plays its own sound, with no buzz, and the glow stays put.
- An idle re-pulse nudges after a pause.
- Finishing the song gives a gentle celebration and returns to free play.
- A long idle also returns to free play.

All four songs are public domain. Each fits C4–C5 on white notes only:

| Song | Range |
|---|---|
| Twinkle | C–A |
| Mary | C–G |
| Hot Cross Buns | C–E |
| Row Row | C–C' |

## 2. Shell, Quiet Mode, and Wind-Down

These behaviors are proposed defaults from the brainstorm. The user hasn't chosen them, so confirm each one when its ticket is triaged: navigation, Quiet Mode softening, Wind-Down, and ambient beds off. The same applies to the glossary terms (§4) and the art approach.


- **Navigation.** Home Hub → Music Toy → Music Corner → an instrument. The 0.8 s Home hold on an instrument returns to the Music Corner; on the Music Corner it returns to the playroom. The final rule is to confirm in ticket 03. Transitions use the Phase 3 cream storybook fade.
- **Quiet Mode.** Instruments stay playable. Loud hits, such as the cymbal, are softened rather than muted. This deliberately departs from the `loudAlert` mute in `RoutedAudioPort`.
- **Wind-Down.** The current song phrase finishes, then the scene dims. Notes still play, softer. Song Pictures are hidden.
- **Ambient beds** (from Phase 3 ticket 06) are off in the Music Corner and on the instruments.
- **Audio scoping.** Note playback goes through `RoutedAudioPort` (master volume and Quiet Mode) and `ScreenScopedAudioPort` (an outgoing screen is muted).

## 3. Audio

- A native **low-latency note engine** on iOS (`AVAudioEngine`), with every instrument note preloaded in memory.
  - New port method: `AudioPort.playNote(Instrument, NoteId, {double volume})`, where `NoteId` is a pitch for the xylophone and piano or a drum part for the drums.
  - Target: under about 30 ms from tap to sound on the iPad (to be confirmed by measurement).
  - It extends Phase 3 ticket 06's native audio work rather than replacing it.
- **Samples.**
  - Source: real recorded xylophone, piano and drum notes from CC0 or public-domain libraries.
  - Format: trimmed, normalized, and converted to the app's WAV format. The current assets are 16-bit PCM mono at 22050 Hz (all 31 files checked with `file` on 2026-12-07; ticket 02 adds an asset test that pins the chosen format); whether instruments use 44.1 kHz is open.
  - Licensing: the user approves each source and its license before anything is bundled.
  - Tooling: a repeatable import script lives in `tool/`.

## 4. Glossary additions

- **Music Corner:** a new kind of Home Hub destination. It is a `WorldId` whose stage is a picker of Instruments. It is neither a World nor an Activity.
- **Instrument:** a free-play musical stage opened from the Music Corner. It is World-like.
- **Song:** a guided, Activity-like note sequence on an Instrument, started from a Song Picture.
- **Song Picture:** the icon-only button that starts a Song. "Card" is on the glossary's _Avoid_ list, so this term is used instead.
- **Music Toy:** the playroom entry for the Music Corner. This stretches "Toy" (today an object inside a World). Accept the stretch or rename it in ticket 03.

## 5. Tickets

| # | Ticket | Blocked by |
|---|---|---|
| 01 | Native low-latency note engine and latency check | Phase 3 ticket 06 |
| 02 | Instrument sample sourcing, licensing, and import tool | Phase 3 merged (research may start early) |
| 03 | Music Corner destination, Music Toy, and navigation | Phase 3 merged |
| 04 | Xylophone free play | 01, 02, 03 |
| 05 | Piano free play | 01, 02, 03 |
| 06 | Drums free play | 01, 02, 03 |
| 07 | Songs and guided play on xylophone and piano | 04, 05 |
| 08 | Guided drums | 06, 07 |
| 09 | Walkthrough, verification, and toddler playtest | 03–08 |

## 6. Open questions

- ~~Amend Phase 3 ticket 06 to build its native audio on `AVAudioEngine`.~~ Done 2026-12-07: ticket 06's scope now requires it.
- Sample rate: 22050 Hz or 44.1 kHz.
- Piano black keys: playable but never guided, or omitted.
- Drum mapping per song: a fixed rule (low note → big drum) or a hand-authored pattern.
- Music Toy slot: shelf or rug, and how much backdrop editing. It must pass the hit-target test at 667×375.
- Latency fallback if the target is missed.
- Idle timeout for leaving a guided song (around 20 s?).
- Spoken song intros. These depend on Phase 3 ticket 06's warm-voice pipeline.

## 7. Verification

- `fvm flutter analyze` is clean, `fvm flutter test` is green, and `fvm flutter test -d flutter-tester integration_test/ipad_walkthrough_test.dart` is green, now covering the Music Corner and all three instruments.
- Song data unit tests check that every note is in C4–C5 on white keys, and that each song matches its reference melody.
- The latency measurement on the iPad is recorded in ticket 01.
- A toddler playtest of about 10 minutes covers free play on each instrument and at least one guided song.
