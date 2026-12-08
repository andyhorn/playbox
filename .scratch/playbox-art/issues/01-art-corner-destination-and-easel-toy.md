# 01 — Art Corner Destination, Easel Toy & Navigation

Status: needs-triage
Blocked by: Phase 3 merged; the art-generation tool decision (see spec §5). Shares the corner pattern with `.scratch/playbox-music/issues/03-music-corner-destination-and-music-toy.md`; whichever lands first builds it.

## Goal
Add the Art Corner as a Home Hub destination: an easel toy in the playroom fades into a corner with two big icon-only choices, Tracing and Dots.

## Scope
- **Destination wiring:**
  - add `WorldId.artCorner` and its `WorldDefinition` (with an entry sound);
  - add an arm to `WorldStageRouter`;
  - build an `ArtCornerStage` with two icon-only mode tiles, each with a semantics label.
- **Easel Toy in the playroom:**
  - Warm Picture-Book art through the Phase 3 pipeline (`.scratch/playbox-phase-3-polish/spec.md` §2);
  - a new `_slots` entry, plus updates to `test/ui/home_hub_view_test.dart` (the placement table and 'playroom hit targets');
  - any backdrop edit the slot needs.
- **Art Corner art:** the corner backdrop and the two mode-tile icons (Tracing and Dots), through the same pipeline.
  - Resolve playroom capacity together with the Music Toy: seven toys, or one shared "Play Corner" toy.
- **Navigation:** the Home-hold rule. From a mode, Home goes back to the Art Corner; from the Art Corner, it goes to the playroom. Use the storybook fade.
- **Wind-Down:** dims the corner. Tiles stay tappable.
- **Glossary:** add Art Corner, Trace Path, Dot Picture and Easel Toy.

## Acceptance
- The playroom passes 'playroom hit targets' at all four viewports with the new toy, and shows no `Text`.
- Both tiles open their mode, and the Home hold follows the confirmed rule.
- The walkthrough enters and leaves the Art Corner.
- During Wind-Down, both mode tiles stay tappable.
- `GLOSSARY.md` has the Art Corner, Trace Path, Dot Picture and Easel Toy entries.
