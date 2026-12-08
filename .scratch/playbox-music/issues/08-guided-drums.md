# 08 — Guided Drums

Status: needs-triage
Blocked by: 06, 07

## Goal
Guided songs on the drums. The drum to hit glows, and each hit plays the next melody note (in a music-box or xylophone timbre) over the drum sound, so the child "plays" the tune with drums.

## Scope
- Choose the melody timbre: xylophone samples (already sourced in ticket 02), or a music-box sound, which would need a new sample sourced and approved under ticket 02.
- Decide the drum mapping: a fixed rule (lower note → bigger drum) or a hand-authored pattern per song. Record the decision here.
- Reuse ticket 07's song model and guided controller with a drum mapping layer. A hit on a non-glowing drum plays only that drum, with no buzz, and the glow stays put.
- Song Pictures above the drums, hidden during Wind-Down.

## Acceptance
- Tests: the mapping covers every note of every song; a correct hit plays the drum plus the melody note and advances; a wrong hit plays only the drum; completion and timeout behave as in ticket 07.
