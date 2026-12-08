# Playbox Art Corner — Wide-Path Tracing & Tap-in-Order Connect-the-Dots Spec

**Status:** Draft (needs triage). Starts after Playbox Phase 3 merges.
**Target Platform:** iPad landscape (`1366×1024` fixed virtual canvas), Flutter (FVM) + Flame
**Constraints:**
- Ad-free, 100% offline.
- Zero `Text` on child-facing surfaces; zero error buzzers or fail states.
- Preserve every existing destination, the shell safety guarantees, and the Phase 3 Warm Picture-Book style.

**Source:** `docs/brainstorm/2026-12-07-tracing-and-dots-epic-brainstorm-doc.md`

---

## 1. What we're building

A new **easel toy** in the playroom opens an **Art Corner** with two modes.

**Tracing.** The child drags a friendly traveler along a wide, forgiving path, or around a big shape:
- **Path scenes:** a boat to an island, a bee to a flower, a car to a house, a puppy to a bone.
- **Shapes:** circle (sun), heart, star, square (present).

Staying roughly on the corridor moves the traveler forward. Drifting off pauses it, and lifting the finger keeps the progress made so far. The traced part fills with sparkle. Letters and numbers are out of scope: earlier planning judged them too fine-motor-heavy for age 3 (`.scratch/playbox-v2-letters-numbers/map.md:42`).

**Dots.** Tap-in-order connect-the-dots with 5–8 dots per picture:
- The next dot glows and pulses.
- Tapping it draws the line from the previous dot, with a soft sound.
- A wrong dot wiggles. There is no buzz.
- After the last dot, the outline fills in with the full illustration, which comes to life.

Starter pictures: cat, fish, boat, apple, sun, butterfly, house, duck.

**Flow.** Both modes show **new everyday things** (animals, vehicles and food) in Warm Picture-Book art. Finishing a picture gives a short, calm celebration (Phase 3 sunbursts and paper stars). The next picture comes from a non-repeating shuffle, with no menus.

## 2. Defaults to confirm at triage (proposed in the brainstorm, not chosen by the user)

- **Tracing corridor:**
  - Drifting off the corridor pauses the traveler, lifting the finger keeps progress, and a sparkle fills the traced part.
  - About 120 pt wide on iPad.
  - Forward-only progress.
  - The finger may start anywhere near the traveler.
  - The first finger near the traveler drives it; other pointers are ignored, and a resting palm never blocks.
- **Units:** sizes are in stage units (1366×1024) and scale with the stage. On small screens, dot hit areas never drop below 44 pt on screen, matching the Home Hub minimum-target rule.
- **Starter items:** the specific path scenes, shapes and dot pictures listed in §1. Sun and house go slightly beyond the user's "animals, vehicles and food".
- **Dots:** 5–8 dots per picture, a hit radius of at least 64 pt, and no numbers on the dots.
- **Celebration:** reuse the Phase 3 calm sunbursts and paper stars.
- **Content counts:** about 8 tracing items and about 8 dot pictures.
- **Navigation:** the 0.8 s Home hold goes from a mode back to the Art Corner, and from the Art Corner to the playroom.
- **Wind-Down:** the current picture finishes, then the screen dims. If the child walks away mid-picture, the screen dims after about 15 s idle anyway. Taps get yawns and Zzz.
- **Quiet Mode:** softens sounds.
- **Shared corner pattern:** whichever of the Music and Art epics lands first builds the reusable "corner" destination pattern (`.scratch/playbox-music/issues/03-music-corner-destination-and-music-toy.md`).

## 3. Glossary additions

- **Art Corner:** a corner-style Home Hub destination, the same kind as the Music Corner, holding Tracing and Dots.
- **Trace Path:** a wide corridor that a **Traveler** follows as the child drags.
- **Traveler:** the friendly picture that rides a Trace Path, such as the boat or the bee. This term avoids "character", which is on the Toy entry's _Avoid_ list.
- **Dot Picture:** a tap-in-order connect-the-dots illustration.
- **Easel Toy:** the playroom entry for the Art Corner. The music spec notes the same stretch of the glossary's "Toy" term.

## 4. Tickets

| # | Ticket | Blocked by |
|---|---|---|
| 01 | Art Corner destination, Easel Toy, and navigation | Phase 3 merged; shares the corner pattern with Music ticket 03 |
| 02 | Picture content pipeline: art, path data, and dot data | The art-generation tool decision (see §5) |
| 03 | Tracing mode | 01, 02 |
| 04 | Dots mode | 01, 02 |
| 05 | Walkthrough, verification, and toddler playtest | 01–04 |

## 5. Open questions

- **Art pipeline.** About 16 new illustrations plus outline variants. Phase 3 spec §2 names Gemini `image-generator`, but it was reported unavailable in the 2026-12-07 session, with paid Figma credits as the only alternative. That decision (pending, and also blocking Phase 3 tickets 04 and 05) must be made first.
- **Authoring path and dot data.** Hand-authored Dart point lists, or exported from the design file? A small placement tool may be needed.
- **Corridor tuning.** Should the corridor widen automatically when the child keeps drifting?
- **Spoken counting on dots** ("one, two, three…"). This depends on Phase 3 ticket 06's warm-voice pipeline.
- **Playroom capacity.** A seventh toy, alongside the Music Toy, must pass 'playroom hit targets' at 667×375. Alternatively, Music and Art could share one "Play Corner" toy.

## 6. Verification

- `fvm flutter analyze` is clean, `fvm flutter test` is green, and `fvm flutter test -d flutter-tester integration_test/ipad_walkthrough_test.dart` is green with the Art Corner included.
- Data tests check every path and dot set: in bounds, at least 5 dots, and no two dots closer than 2× the hit radius.
- A toddler playtest of about 10 minutes, covering at least two tracing items and two dot pictures.
