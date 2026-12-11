# Playbox v2 — Letters and Numbers Activities Spec

**Status:** Spec complete (ready to slice into implementation issues).
**Target Platform:** iPad landscape (`1366×1024` virtual Flame stage), Flutter (FVM) + Flame
**Standing Constraints:**
- Ad-free, 100% offline, zero in-app purchases, zero analytics, zero network permissions, zero external links.
- Tuned for **age 3**: non-reading, coarse motor control, forgiving touch targets (`30px` `PaddedHitbox` padding), palm-resting tolerance.
- Continues `docs/adr/0001-flame-play-canvas.md` unchanged; uses canonical terms from `GLOSSARY.md`.

**Wayfinding Map & Decisions:** [map.md](./map.md) (tickets `01`–`12`, all resolved).

---

## 1. Product Scope & Lineup

Playbox v2 introduces three guided **Activities** alongside open-ended **Worlds**:

1. **Letter Find** (English `A–Z`):
   - Presents 3 oversized **Choice Tiles** in a centered row.
   - Shuffle-bag target selection across all 26 letters (`A–Z`, zero automated gating) with mirror-safe distractors.
   - Prompts by letter name by default (`"Find A!"`), or by phonics sound when enabled in **Parent Corner**; reinforces on success with letter name, standard US phonics sound, and revealed anchor word + icon (`"<L>! <L> says /sound/ — <Word>!"`).
   - Display case controlled in **Parent Corner**: `ABC` (uppercase default), `Aa` (pairs), or `abc` (lowercase).

2. **Number Find** (`1–10`, excluding `0`):
   - Presents 3 oversized **Choice Tiles** in a centered row.
   - Shuffle-bag target selection with mirror-safe distractors.
   - Range controlled in **Parent Corner**: `1–5` (default) or `1–10` (zero automated gating).

3. **Count Play** (`1–10`, excluding `0`):
   - Presents an exact target set of `N` rotating Playbox props (`1–5` in a row/arc, `6–10` in a 2×5 grid) in a `Top → Bottom` layout above an oversized **Drop Zone** (`Dump Truck Bed`, `Toy Crate`, or `Woven Basket`) alongside a live incrementing numeral counter.
   - Pure-drag interaction with magnetic snap into the **Drop Zone**, soft spring-back on partial drops, and tap-wiggle hint motion (plus soft bounce/pop on already-counted props).
   - Range controlled by the shared `1–5` / `1–10` **Parent Corner** setting.

### Out of Scope for v2
- Finger / handwriting tracing of letters or numbers (tracked separately in `.scratch/playbox-art/` for shapes/paths).
- Full-word spelling or reading beyond single English letters (`A–Z`) and numbers (`1–10`).
- Parent scoreboards, mastery dashboards, or analytics.
- Non-English alphabets or localization.
- In-app **Parent Voice Recorder** (deferred beyond v2 to keep zero microphone permissions; `VoicePort` preserves a local-file override seam).
- Unrelated deferred v1 ideas (Dino Valley, Ocean Reef, Build-and-Wash Puzzles, Mix-Up Mode, Rigid-Body Physics).

---

## 2. Home Hub & Navigation

- **Static two-row icon-only layout** with zero scrolling:
  - Top row: 2 wider scenic **World** cards (clear of `ParentGateButton`).
  - Bottom row: 3 clean-pastel **Activity** cards separated by generous whitespace:
    - **Letter Find** & **Number Find**: live Flutter mini tiles (`A B C` and `1 2 3`).
    - **Count Play**: illustrated `home_count_play.png` (3 Playbox props hopping into a **Drop Zone**).
- **Zero cross-mode gating:** Every **World** and **Activity** is a peer destination on **Home Hub**.
- **Exit & Replay:**
  - `0.8s` `HomeHoldButton` hold-to-exit returns to **Home Hub**.
  - Top-center pulsing **Speaker** button replays the current **Prompt** on demand.
  - Distinct entry chime and immediate first spoken **Prompt** on entering an **Activity**.
- **Wind-Down on Home Hub:** Calm starry twilight palette with all 5 cards tappable straight into sleeping stages.

---

## 3. Feedback, Pacing & Ergonomics (Prototype-Validated)

Validated via the throwaway Flame/Flutter prototype (`lib/prototype/activity_feel_prototype_main.dart`, ticket `11`) with **Balanced** defaults locked:

### Find Activities (`Letter Find`, `Number Find`)
- **Choice Tiles:** `260px` tile size, `64px` tile gutter, `30px` `PaddedHitbox` padding (virtual `1366×1024` coordinates).
- **Success:** Calm golden glow/sparkles + ascending chime + full spoken reinforcement; inputs locked during reinforcement, then auto-advance `900ms` post-voice.
- **Misses (progressive spotlight so the child always finishes):**
  - **Miss 1:** Soft plunk + gentle wobble back to full brightness + calm prompt repeat.
  - **Miss 2:** Target tile glows gently.
  - **Miss 3+:** Wrong tiles dim so the target is unmistakable.
- **Idle & Debounce:** Gentle idle nudge (~`6–8s` prompt repeat, ~`6–8s` target pulse, then quiet); `350ms` bounce debounce with clean voice cutover.
- **Mini-round Finale:** 5-prompt mini-rounds ending with a brief star/prop shower celebration (zero scores or menus).

### Count Play
- **Layout:** `Top → Bottom` (`CountPlayLayout.topToBottom`), up to 10 props in a 2×5 grid above the **Drop Zone**.
- **Sizing & Snap:** `122px` prop size, `28px` grid gutter, `80px` magnetic snap margin around the **Drop Zone**, `30px` `PaddedHitbox` padding.
- **Recovery & Hints:** `320ms` partial-drop spring-back; `Playful` tap-wiggle hint (`30px` hop distance, `0.22 rad` tilt) when tapped instead of dragged.

---

## 4. Quiet Mode & Wind-Down in Activities

- **Quiet Mode:** App-wide calm audio profile suppressing `loudAlert` and attenuating all remaining **World** and **Activity** SFX and spoken **Prompts** to ~`65%` of Master Volume (`masterVolume × (quietMode ? 0.65 : 1.0)`), with toned-down sparkles and visual-only idle nudges.
- **Wind-Down:**
  - On timer expiry, finishes the current **Prompt** (~`15s` idle fallback; immediate on `"Wind Down Now"`), then dims (`Nightness` `0 → 1`) to a starry sleeping stage matching **Worlds** (`NightSkyComponent`).
  - Sleeping stage plays yawn/chime + `Zzz`s on tap with zero spoken prompts; entering from **Home Hub** during **Wind-Down** goes straight to sleep; **Wake Up** starts a fresh **Prompt** cleanly.

---

## 5. Audio, Voice & Typography / Assets

- **Spoken Audio (`VoicePort`):**
  - Bundle pre-rendered 64–96 kbps mono AAC-LC `.m4a` clips (~130–145 clips, ~1.5–2.2 MB total; WAV masters checked in outside bundle; never `.ogg`).
  - Sourced via permissive open-weight TTS with an audition/trim gate for the 26 isolated US phonics (human-pack fallback if schwa-heavy).
  - Single-channel interruptible `VoicePort` alongside `AudioPort`, sharing one `audioplayers` / `flame_audio` backend on iOS `.ambient` (respects hardware Silent Mode) and keeping an override seam for future local/parent recordings.
- **Typography:**
  - Bundle **Andika Bold 700** (SIL OFL, open-top `4` via `cv04=1` / TypeTuner).
  - Uniform ivory `#FFFDF7` **Choice Tiles** with `#1E293B` ink (`~136–152pt` single glyphs, `~124pt` for `10`, `~108–116pt` `Aa` pairs, `~128–144pt` **Count Play** counter).
- **Sprites & Props:**
  - Locked 26-word US-phonics anchor catalog (`A` Apple … `C` Cat … `F` Fire truck … `T` Turtle … `X` Fox … `Z` Zebra).
  - Reuses matching v1 **World** PNG sprites plus 6 rotating **Count Play** props and 3 open-top **Drop Zones** (`Dump Truck Bed`, `Toy Crate`, `Woven Basket`) with curated thematic pairings (30 net-new PNGs total).

---

## 6. Architecture & Parent Corner Controls

- **Rendering Architecture:**
  - All-Flame canvas (`PlayboxActivityGame` at `1366×1024`) inside one shared Flutter `ActivityStageView` shell with `HomeHoldButton` + top-center pulsing Speaker button.
  - Generalizes `BundledSprite`, `NightSkyComponent`, `PaddedHitbox`, `playReactionTween`, and particle helpers.
- **State & Controllers:**
  - Two pure-Dart controllers (`FindActivityController` and coordinate-free semantic `CountPlayController`) sharing an Activity session core beside `WorldController`.
  - Sealed `ActiveDestination` on `PlayboxController`.
  - Dedicated `ActivitySettingsController` alongside `ParentSettingsController` with camelCase string-backed persistence keys (`letterCase`, `letterPromptMode`, `numberRange`, safe default fallbacks).
- **Parent Corner Layout & Live Apply:**
  - Single scrollable `~520–560pt` modal column split into `Audio & Wind-Down` (updated **Quiet Mode** calm-profile subtitle) and `Activities` (uniform `SegmentedButton`s: `ABC | Aa | abc`, `Letter Names | Phonics Sounds`, `1–5 | 1–10` with 1-line helper subtitles).
  - Pauses active **Activity** timers and speech while open.
  - Live apply on close: immediate `Letter Case` tile refresh (canonical mirror-safety), next-**Prompt** + Speaker-replay `Letter Prompt Mode`, and smart `Number Range` apply (swapping immediately on close only when narrowing `1–10 → 1–5` invalidates an on-screen `6–10` **Prompt**).
