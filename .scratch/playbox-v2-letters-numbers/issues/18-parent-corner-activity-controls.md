# 18: Parent Corner Activity controls and live-apply behavior

**What to build:** Add `ActivitySettingsController` (persisted `letterCase`, `letterPromptMode`, `numberRange` with safe default fallbacks) and the `Activities` section in **Parent Corner** (`ABC | Aa | abc`, `Letter Names | Phonics Sounds`, `1–5 | 1–10` segmented controls with 1-line helper subtitles + updated **Quiet Mode** calm-profile subtitle), pausing active **Activity** timers and speech while open and applying changes live on close.

**Blocked by:** 15 (Letter Find Activity), 16 (Number Find Activity), 17 (Count Play Activity)

**Status:** ready-for-agent

- [ ] `ActivitySettingsController` persists `letterCase`, `letterPromptMode`, and `numberRange` cleanly with safe default fallbacks (`ABC`, `Letter Names`, `1–5`) and zero writes on construction.
- [ ] **Parent Corner** displays a single scrollable `~520–560pt` modal column split into `Audio & Wind-Down` (updated **Quiet Mode** subtitle) and `Activities` segmented controls.
- [ ] Opening **Parent Corner** pauses active **Activity** idle timers and speech; closing applies `Letter Case` immediately to on-screen tiles, applies `Letter Prompt Mode` on next **Prompt** + Speaker replay, and swaps `Number Range` immediately only when narrowing `1–10 → 1–5` invalidates an on-screen `6–10` **Prompt**.
- [ ] Unit and widget tests cover persistence, live-apply rules, and pause/resume on open/close.
