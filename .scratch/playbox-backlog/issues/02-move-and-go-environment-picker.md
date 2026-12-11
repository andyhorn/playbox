# 02 — Move & Go: replace auto-switching with an environment picker

Status: resolved
Type: feature

## Goal
The two Move & Go environments must **not** auto-switch. The player chooses which environment to play in via a picker control.

## Acceptance
- No automatic environment change during play.
- A picker control lets the player choose between the two environments; the choice persists for the session.
- Picker is usable by a 3-year-old (big, icon-based, zero `Text`) and respects the shell's safety guarantees.

## Open questions
- Default environment on first open? Remember across launches?
- Picker placement (corner vs. start screen) so it isn't tapped accidentally mid-play.

## Decisions (triaged 2026-12-11)
- Default environment on open: City.
- Persistence: session-only (does not persist across app launches).
- Placement: top-corner big icon picker (text-free, positioned away from mid-play tap areas).

## Comments

- Resolved: auto-switching removed; a two-icon picker (City Street, Forest Trail) sits top-right under the Parent Gate, hidden during Wind-Down sleep.
- The choice is held in `PlayboxApp` state, so it survives a Home round-trip but resets on relaunch (session-only).
- Also fixed a bug found while testing Forest: it drew city shop fronts instead of pines.
