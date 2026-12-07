# Parent Corner controls and layout for Activities

Type: grilling
Status: resolved
Blocked by: 02, 06

## Question

[Age-3 letters and numbers pedagogy and content scope](./02-pedagogy-and-content-scope.md) introduces three new parent-facing **Activity** settings into **Parent Corner**:
1. **Letter Case** (3-way switch: `Uppercase` [default] / `Upper + Lower pairs` / `Lowercase`)
2. **Letter Prompt Mode** (2-way switch: `Letter Names` [default] / `Phonics Sounds`)
3. **Number Range** (2-way switch: `1–5` [default] / `1–10`)

Once [Spoken voice sourcing and Parent Voice Recorder decision](./06-voice-sourcing-and-parent-voice.md) also determines whether Parent Voice controls belong in v2, how should **Parent Corner** organize, label, persist (`shared_preferences`), and apply these settings (for example, live-applying on next prompt vs. restart) while keeping **Parent Corner** calm and uncluttered behind the 3-second **Parent Gate**?

## Comments

- **2026-12-06 (Unblocked by resolved voice sourcing):** [Spoken voice sourcing and Parent Voice Recorder decision](./06-voice-sourcing-and-parent-voice.md) deferred Parent Voice Recorder beyond v2, so this ticket is now unblocked and scoped strictly to the three **Activity** controls above (Letter Case, Letter Prompt Mode, Number Range) alongside existing audio/session controls.

## Answer

### 1. Modal Layout & Grouping (`ParentCornerOverlay`)
- **Single scrollable column (`~520–560pt` max width):** Preserve v1's calm, centered card silhouette (`SingleChildScrollView` inside `ParentCornerOverlay`) rather than switching to a multi-column or tabbed dialog.
- **Two clear section headers:**
  1. **`Audio & Wind-Down`** — existing **Master Volume** slider, **Quiet Mode** toggle, and **Wind-Down** controls (`10 min`, `15 min`, `20 min`, `Sleep Now`, active countdown / `Wake Up` banner).
  2. **`Activities`** — the 3 new letters & numbers controls below a subtle divider, always visible and editable regardless of whether the parent opened **Parent Corner** from **Home Hub**, a **World**, or an **Activity**.
- **No extra chrome:** Zero "Reset Defaults" button (every Activity control is a single-tap segmented control with the age-3 default in the leftmost slot), zero scoreboards, and zero voice-recording UI (deferred beyond v2).

### 2. Controls, Labels & Copy
- **Uniform `SegmentedButton` controls for all 3 Activity settings** (each with a concise 1-line helper subtitle):
  1. **Letter Case:** `SegmentedButton<LetterCase>` with self-demonstrating segments **`ABC`** (default) | **`Aa`** | **`abc`** and helper subtitle `"Letters shown on Letter Find tiles"`.
  2. **Letter Prompt Mode:** `SegmentedButton<LetterPromptMode>` with segments **`Letter Names`** (default) | **`Phonics Sounds`** and helper subtitle `"Ask \"Find B\" vs. \"Find /b/\" (always reinforces both)"`.
  3. **Number Range:** `SegmentedButton<NumberRange>` with segments **`1–5`** (default) | **`1–10`** and helper subtitle `"Applies to Number Find and Count Play"`.
- **Updated Quiet Mode subtitle:** Replace v1's `"Silences loud sirens while keeping soft chimes"` in `lib/ui/parent_corner_overlay.dart` with v2-accurate calm-profile copy such as `"Silences loud alerts and softens sounds, voices, and sparkles"` (aligning with [Quiet Mode and Wind-Down behavior inside Activities](./05-quiet-mode-and-wind-down-in-activities.md)).

### 3. Controller Ownership & Persistence (`SettingsStore` / `shared_preferences`)
- **Dedicated `ActivitySettingsController` alongside `ParentSettingsController`:** Create a separate pure-Dart `ChangeNotifier` (`ActivitySettingsController`) backed by the same `SettingsStore` port rather than expanding `ParentSettingsController`, mirroring the clean **World**/**Activity** separation from [Rendering architecture for Activities (Flame canvas vs Flutter widgets)](./09-activity-rendering-architecture.md). `ParentCornerOverlay` accepts both controllers and listens to both.
- **CamelCase string-backed keys (`ActivitySettingsKeys`):** Match v1's unprefixed camelCase convention in `ParentSettingsKeys`:
  - `letterCase` → `LetterCase` (`'uppercase'` [default], `'upperAndLower'`, `'lowercase'`)
  - `letterPromptMode` → `LetterPromptMode` (`'letterName'` [default], `'phonicsSound'`)
  - `numberRange` → `NumberRange` (`'oneToFive'` [default], `'oneToTen'`)
- **Safe fallback on unknown values:** Any missing, unrecognized, or corrupt stored string falls back cleanly to the age-3 default (`uppercase`, `letterName`, `oneToFive`) without throwing.

### 4. Overlay Pause Semantics While `ParentCornerOverlay` Is Open
- **Pause active Activity timers & speech:** While `ParentCornerOverlay` is open over an active **Activity**, pause the Activity controller's idle-nudge, celebration auto-advance, and scheduled **Wind-Down** grace-inactivity timers, and immediately stop any in-flight spoken **Prompt** via `VoicePort` so voices do not play behind the modal.
- **Clock & Wind-Down consistency:** `ParentSettingsController.tick()` continues evaluating the scheduled **Wind-Down** wall-clock countdown normally while **Parent Corner** is open:
  - Tapping **`Sleep Now`** enters the sleeping night stage immediately (already asleep when **Parent Corner** closes, per [Quiet Mode and Wind-Down behavior inside Activities](./05-quiet-mode-and-wind-down-in-activities.md)).
  - If a scheduled **Wind-Down** timer expires while **Parent Corner** is open, the ~15s grace-inactivity timer resumes once **Parent Corner** closes so the child still finishes their active **Prompt** cleanly.
  - When **Wind-Down** is already active, changing Activity settings still persists immediately and takes effect on the first fresh **Prompt** after **Wake Up** or next calendar day.

### 5. Mid-Activity Live-Apply Rules on Close
- **`Letter Case` (immediate visual update):** Visible **Choice Tiles** in **Letter Find** re-render immediately in the newly selected case (`ABC` / `Aa` / `abc`) without resetting the current **Prompt**. Mirror-safe distractor exclusion (`B/D`, `P/Q`, `M/W`) is enforced by canonical letter identity across all cases so switching case mid-Prompt can never introduce a mirror conflict.
- **`Letter Prompt Mode` (next Prompt + immediate Speaker replay):** Changing `Letter Names` ↔ `Phonics Sounds` does not fire startling auto-speech when **Parent Corner** closes; it applies automatically starting on the next **Prompt**, and tapping the top-center Speaker button immediately replays the current **Prompt** using the newly chosen mode.
- **`Number Range` (smart live-apply):**
  - Expanding `1–5` → `1–10` (or narrowing `1–10` → `1–5` when the current target and all visible distractors are already within `1–5`) keeps the current **Prompt** intact and rebuilds the shuffle bag for the next **Prompt**.
  - Narrowing `1–10` → `1–5` when an active **Number Find** target/distractor or **Count Play** target is `6–10` cleanly swaps to a fresh `1–5` **Prompt** (and speaks it) when **Parent Corner** closes, rebuilding the shuffle bag for `1–5`.

### 6. Domain & ADR Check
- **`GLOSSARY.md`:** Existing **Parent Corner** definition already covers audio, session, and Activity preferences (letter/number options) — no glossary edits needed.
- **ADR:** No ADR needed (separate `ActivitySettingsController` and single-column modal layout are low-friction and easy to revise).
