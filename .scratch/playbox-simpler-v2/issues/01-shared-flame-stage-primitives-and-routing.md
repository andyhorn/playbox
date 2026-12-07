# 01: Extract shared Flame stage primitives and World stage routing seam

**What to build:** Prepare the Playbox **World** stage architecture so **Fire Station** and **Dig Site** can each run their own focused Flame play canvas and Flutter overlay without duplicating shared visual helpers—while keeping both existing **Worlds**, **Home Hub**, **Parent Gate**, **Parent Corner**, **Quiet Mode**, and **Wind-Down** working identically for the user.

**Blocked by:** None (can start immediately)

**Status:** resolved

- [x] Shared bundled 2D sprite loading and Wind-Down dimming helpers work inside any Flame **World** game rather than being coupled to the legacy generic sandbox game.
- [x] Shared starry night-sky overlay, Wind-Down ground dimming, and reusable particle burst/stream/rising-Zzz helpers are available for both reworked **Worlds** without duplicating visual code.
- [x] The **World** stage host routes each **World** identifier through a clear per-**World** dispatch seam (still hosting the existing v1 **Fire Station** and **Dig Site** experiences unchanged until Tickets 02 and 03 swap them in) while preserving the 0.8-second top-left Home hold button.
- [x] All existing unit, widget, and bundled sprite tests continue to pass and static analysis reports zero warnings or errors.

## Comments

- Resolved on `feat/playbox-simpler-v2` via `1d73d67` (and refined in `87e4cd1`).
