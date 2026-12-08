# 04 — Dots Mode

Status: needs-triage
Blocked by: 01, 02

## Goal
Tap-in-order connect-the-dots. The next dot glows. Tapping it draws the line from the previous dot. After the last dot, the outline fills in with the full illustration, which comes to life.

## Scope
- **`DotsController`** (a `ChangeNotifier`, injected `Clock` and `AudioPort`):
  - holds the next-dot index and a pulse-version counter, following Move & Go's pattern (`lib/controllers/move_and_go_controller.dart:267, 309-310`);
  - a correct tap draws a line and advances;
  - a wrong dot wiggles, with no buzz and no reset;
  - an idle re-pulse nudges the child, except in Quiet Mode or when Wind-Down is pending.
- **Flame rendering:**
  - dots with a hit radius of at least 64 pt;
  - a line-draw animation;
  - after the last dot, a cross-fade from the outline to the full-colour reveal, then a short animation.
- **Flow:**
  - a calm celebration;
  - the next picture comes from a non-repeating shuffle.
- **Wind-Down and Quiet Mode:** handled as in ticket 03, including the 15 s idle fallback.
- No `Text`, and no numbers on the dots. Optional spoken counting is an open question in the spec.

## Acceptance
- Controller tests cover:
  - correct advance;
  - a wrong-dot wiggle with no penalty;
  - idle-nudge gating;
  - completion and reveal;
  - shuffle.
- Widget tests at 1366×1024 and 667×375 cover:
  - every dot is tappable and on screen;
  - no dot overlaps Home or the Parent Gate;
  - Wind-Down.
