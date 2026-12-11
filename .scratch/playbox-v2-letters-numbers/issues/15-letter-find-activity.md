# 15: Letter Find Activity (A–Z loop, progressive misses, and Wind-Down)

**What to build:** Build the full **Letter Find** **Activity** playable end-to-end: shuffle-bag `A–Z` **Prompts**, 3 oversized ivory **Choice Tiles** (`260px` / `64px` gutter / `30px` `PaddedHitbox`) with mirror-safe distractors, Speaker replay, `350ms` bounce debounce, progressive Miss 1 / Miss 2 / Miss 3+ spotlight, gentle idle nudge, golden glow + anchor word/icon reveal + `900ms` post-voice advance, 5-prompt mini-round finale, Quiet Mode attenuation, and Wind-Down finish-then-sleep behavior.

**Blocked by:** 13 (`VoicePort` & `ActivityStageView`), 14 (Spoken voice clips & Activity sprites)

**Status:** ready-for-agent

- [ ] Entering **Letter Find** plays a distinct entry chime, speaks the first `A–Z` **Prompt** immediately (respecting Quiet Mode), and presents 3 oversized ivory **Choice Tiles** with mirror-safe distractors.
- [ ] Tapping the target locks inputs, plays golden glow/sparkles + ascending chime + `"<L>! <L> says /sound/ — <Word>!"` with revealed anchor icon, and auto-advances `900ms` after voice completion.
- [ ] Misses follow Miss 1 (soft plunk + wobble + calm repeat), Miss 2 (target glows), and Miss 3+ (wrong tiles dim) so the child always succeeds; idle nudges repeat the prompt once, pulse the target once, then stay quiet.
- [ ] Every 5 **Prompts** ends with a brief calm star/prop shower finale before continuing seamlessly.
- [ ] **Wind-Down** finishes the active **Prompt** (~`15s` idle fallback; immediate on `"Wind Down Now"`) before dimming to the starry sleeping stage, and wakes cleanly to a fresh **Prompt**.
- [ ] Controller and Flame interaction tests cover shuffle-bag non-repetition, mirror-safe distractors, miss progression, debounce, and Wind-Down lifecycle.
