# 05 — Piano Free Play

Status: needs-triage
Blocked by: 01, 02, 03

## Goal
A Piano stage in the Music Corner where every tap plays its note instantly, overlapping notes ring out, and there is nothing to get wrong.

## Scope
- Layout: 8 chunky white keys, C4–C5. Decide black keys: 5 playable but never guided, or omitted. White keys stay at or above the minimum toddler target size.
- Warm Picture-Book art, with a press animation (squash, bounce or glow) on each tap.
- Raw-pointer multi-touch, following the existing `Listener` pattern. A resting palm never blocks other taps, and each new pointer plays its own note.
- Notes play through `AudioPort.playNote` via the screen-scoped, routed port. Notes are preloaded when the Music Corner opens (ticket 01). If this ticket lands before 04, it wires the Music Corner's `preloadInstrument` calls, as described in ticket 04.
- Wind-Down: the scene dims, and the stage passes a lower `volume` to `playNote` so sounds play softer. Quiet Mode: notes play at the routed volume.
- Zero `Text`. Each playable target has a semantics label (the note name).
- A Song Picture row placeholder is left for ticket 07/08, hidden until then.

## Acceptance
- Widget tests cover: every target plays its own note; simultaneous taps each play; palm rest; Wind-Down and Quiet Mode routing; target sizes and on-screen bounds at 1366×1024 and 667×375, with no overlap with the Home and Parent Gate buttons.
- On-device check: taps feel instant (ticket 01's target).
