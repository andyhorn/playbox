# 03 — Music Corner Destination, Music Toy & Navigation

Status: needs-triage
Blocked by: Phase 3 merged (playroom Home Hub, storybook fade, art pipeline)

Shares the corner pattern with `.scratch/playbox-art/issues/01-art-corner-destination-and-easel-toy.md`. Whichever lands first builds the reusable corner destination; the other reuses it.

## Goal
Add the Music Corner as a new Home Hub destination: one Music Toy in the playroom, which fades into a corner showing the three instruments as big picture-toys.

## Scope
- Add `WorldId.musicCorner` and a `WorldDefinition` with an entry sound, a `WorldStageRouter` arm, and a `MusicCornerStage` showing three icon-only instrument tiles (xylophone, piano, drums) with semantics labels.
- **Music Toy in the playroom:**
  - Warm Picture-Book art for the toy, following the Phase 3 pipeline (`.scratch/playbox-phase-3-polish/spec.md` §2).
  - A new `_slots` entry on the shelf or rug.
  - Any backdrop edit needed.
  - Updates to `home_hub_view_test.dart` (placement table, 'playroom hit targets' at all 4 viewports, including 667×375).
- **Navigation:** the Music Corner opens an instrument with the storybook fade. Confirm the Home-hold rule: from an instrument back to the Music Corner, and from the Music Corner to the playroom. Instrument selection lives inside the Music Corner stage, so `PlayboxController` only needs one new world.
- Music Corner backdrop art.
- Ambient bed off in the Music Corner. Wind-Down dims it and keeps the tiles tappable.
- Glossary: add Music Corner, Instrument, Song, Song Picture and Music Toy (or the renamed term) to `GLOSSARY.md`.

## Acceptance
- The playroom shows six toys, or seven if the Art Corner landed first, or one shared corner toy if that option is chosen, with no overlapping hit targets at all four test viewports, and still no `Text`.
- Every instrument tile opens its stage. The Home hold follows the confirmed rule.
- The iPad walkthrough enters and leaves the Music Corner.
