# 02 — Picture Content Pipeline: Art, Path Data & Dot Data

Status: needs-triage
Blocked by: nothing on art tooling. Gemini was reported unavailable on 2026-12-07, and on 2026-12-09 the user chose the Antigravity `agy` CLI as the art tool: Claude generates each image with `agy -p` (Gemini by hand is the fallback) and processes it with `tool/process_storybook_assets.py`, as in Phase 3 ticket 04 (`.scratch/playbox-phase-3-polish/art-prompts.md`).

## Goal
Produce the starter content and a repeatable way to add more. The content is about 8 tracing items (4 path scenes and 4 shapes) and about 8 dot pictures of everyday things. Each comes with art plus the data that drives it.

## Scope
- **Art.** Warm Picture-Book illustrations for every item:
  - Tracing scenes: a backdrop and a moving traveler.
  - Shapes: the shape art plus a "come alive" final state.
  - Dot pictures: a faint outline state and the full-colour reveal state.
- **Data model.** Pure Dart, in stage coordinates (1366×1024):
  - `TracePath`: a polyline or spline, the corridor width, and the traveler asset.
  - `DotPicture`: an ordered dot list and the outline and reveal assets.
- **Authoring.** Choose hand-authored Dart lists or export from the design file. If needed, add a small debug placement overlay to position dots and paths over each illustration.
- **Sounds.** A soft dot-tap, a line-draw and a completion sound, sourced through Phase 3 ticket 06's SFX pipeline.
- **Approval.** The user approves the art before it is bundled.

## Acceptance
- Every item has art and data.
- Data tests check:
  - every point is inside the stage;
  - every dot picture has at least 5 dots;
  - no two dots are closer than 2× the hit radius;
  - open paths have distinct start and end points;
  - closed shapes (circle, heart, star, square) have a marked start/end seam, with no other self-overlap.
- An asset test checks that every referenced PNG exists.
