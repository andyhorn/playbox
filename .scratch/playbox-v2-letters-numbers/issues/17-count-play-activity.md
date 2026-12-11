# 17: Count Play Activity (pure-drag 1–10 props into Drop Zones)

**What to build:** Build the full **Count Play** **Activity** playable end-to-end: `Top → Bottom` layout (`1–5` in a row/arc, `6–10` in a 2×5 grid), rotating Playbox props (`122px`, `28px` gutter, `30px` `PaddedHitbox`), `80px` magnetic snap into curated **Drop Zones** (`Dump Truck Bed`, `Toy Crate`, `Woven Basket`), `320ms` partial-drop spring-back, `Playful` tap-wiggle hint (`30px` hop, `0.22 rad` tilt), live incrementing **Andika** numeral counter, soft bounce on already-counted props, 5-prompt finale, Quiet Mode, and Wind-Down behavior.

**Blocked by:** 13 (`VoicePort` & `ActivityStageView`), 14 (Spoken voice clips & Activity sprites)

**Status:** ready-for-agent

- [ ] **Count Play** spawns an exact target set of `N` rotating Playbox props (`1–5` or `6–10`) above a curated **Drop Zone** with a live incrementing numeral counter.
- [ ] Pure-drag with palm-resting tolerance snaps props within the `80px` **Drop Zone** margin, increments the counter with spoken count reinforcement, and springs partial drops back in `320ms`.
- [ ] Tapping an uncounted prop triggers the `Playful` tap-wiggle hint instead of counting it; tapping an already-counted prop gives a soft bounce/pop.
- [ ] Completing all `N` props triggers the calm celebration + `900ms` post-voice advance, with a 5-prompt mini-round finale, Quiet Mode attenuation, and Wind-Down finish-then-sleep.
- [ ] Controller and Flame drag/snap/spring-back tests cover `1–5`, `6–10` 2×5 grids, partial drops, tap-wiggle, and Wind-Down.
