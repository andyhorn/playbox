# 03 — Tracing Mode

Status: needs-triage
Blocked by: 01, 02

## Goal
The child drags a traveler along a wide, forgiving path or around a big shape. Staying roughly on the path moves it forward, drifting off pauses it, and finishing brings the scene to life.

## Scope
- **`TracingController`** (a `ChangeNotifier`, injected `Clock` and `AudioPort`):
  - progress along the current `TracePath`, from 0 to 1, forward only;
  - the driving pointer is the first finger that lands within about 1.5× the corridor width of the traveler; other pointers are ignored;
  - a finger inside the corridor advances progress to the nearest forward point;
  - outside the corridor, progress pauses;
  - lifting the finger keeps progress;
  - progress is monotonic in arc length. For closed shapes, the start/end seam is crossed only once progress reaches at least 0.95, which completes the shape.
- **Flame rendering:**
  - a soft centre guide line;
  - a sparkle trail on the traced part;
  - the traveler rides the path, rotating to face its direction of travel.
- **Flow:**
  - on completion, the scene comes alive with a calm celebration;
  - the next item comes from a non-repeating shuffle;
  - no menu.
- **Wind-Down:** the current item finishes, then the screen dims. If the child walks away mid-item, the screen dims after about 15 s idle anyway. Quiet Mode softens sounds.
- No `Text`.

## Acceptance
- Controller tests cover:
  - advancing within the corridor;
  - pausing outside it;
  - no backward progress;
  - lift and resume;
  - only the driving pointer counts;
  - completion, including a closed shape that completes only when it crosses the seam at progress ≥ 0.95;
  - the 15 s idle dim during Wind-Down when the item is abandoned;
  - the shuffle never repeats until the set is exhausted.
- Widget tests at 1366×1024 and 667×375 cover:
  - the drag flow;
  - palm rest;
  - Wind-Down.
