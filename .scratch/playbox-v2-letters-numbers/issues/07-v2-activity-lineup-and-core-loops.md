# Concrete v2 Activity lineup and interaction loops

Type: grilling
Status: resolved
Blocked by: 01, 02, 03

## Question

Grounded in [Activity theming and relationship to Worlds](./01-activity-theming-and-world-relationship.md), [Age-3 letters and numbers pedagogy and content scope](./02-pedagogy-and-content-scope.md), and [Right and wrong feedback design for a 3-year-old](./03-right-wrong-feedback-for-age-3.md), which exact letters and numbers **Activities** should ship in v2 (e.g., 2–4 distinct **Activities**), and what is the core touch/drag interaction loop for each one? For every chosen **Activity**, pin down the on-screen choice count (to keep targets huge and palm-tolerant for age 3), the prompt trigger/replay behavior, and how rounds flow.

## Answer

### 1. v2 Activity Lineup (3 Focused Activities)
Playbox v2 ships **3 distinct, focused Activities** as peer destinations alongside v1's 2 **Worlds** (Fire Station, Dig Site) on the **Home Hub** (5 total destinations), giving a 3-year-old one unmistakable interaction loop per card with zero mid-session mode shifts:

1. **Letter Find** (Letters `A–Z`):
   - **Stage & Choices:** Clean uncluttered stage with **3 oversized Choice Tiles** arranged in a single centered horizontal row (~240–280pt square targets with generous gutters for coarse motor control and palm tolerance).
   - **Display & Pedagogy:** **Choice Tiles** show pure letter glyphs (honoring **Parent Corner** Letter Case: `Uppercase` default, `Aa` pairs, or `Lowercase`). Prompts ask by letter name (`"Find B!"`) or primary phonics sound (`"Find /b/!"`) per **Parent Corner** Letter Prompt Mode.
   - **Core Loop:** Entry plays `activityEntryChime` and immediately speaks the first **Prompt**. Tapping the target **Choice Tile** locks inputs, triggers warm golden glow + sparkle burst + anchor-word/icon reveal + `activityCorrectChime` + full spoken reinforcement (`"B! B says /b/ — Bus!"`), and auto-advances ~0.8–1.0s post-voice. Wrong taps follow [Right and wrong feedback design for a 3-year-old](./03-right-wrong-feedback-for-age-3.md) (Miss 1 soft plunk + gentle horizontal wobble + prompt repeat; Miss 2 warm glow on target; Miss 3+ dim the 2 distractors until tapped).

2. **Number Find** (Numeral recognition `1–5` default, `1–10` in **Parent Corner**):
   - **Stage & Choices:** Clean stage with **3 oversized Choice Tiles** in a single centered horizontal row displaying high-contrast numerals drawn from the active range (`1–5` or `1–10`).
   - **Core Loop:** Identical tap-to-answer and progressive feedback loop to **Letter Find** (`"Find 4!"` → warm glow + sparkle burst + `activityCorrectChime` + spoken confirmation → ~0.8–1.0s post-voice auto-advance).

3. **Count Play** (1-to-1 counting `1–5` default, `1–10` in **Parent Corner**):
   - **Stage & Exact Target Set:** Displays the **exact target set of `N` familiar Playbox props** arranged cleanly (`1–5` in a single row/arc; `6–10` in a tidy 2×5 grid per [Age-3 letters and numbers pedagogy and content scope](./02-pedagogy-and-content-scope.md)) alongside an oversized **Drop Zone** container and a large live written numeral counter (starts empty/0 hidden until the first counted prop, then increments `1`, `2`, `3`…`N`).
   - **Core Loop (Pure Drag with Tap-Wiggle Hint):**
     - Entry plays `activityEntryChime` and immediately speaks `"Let's count to N!"`.
     - The child **drags** uncounted props one by one into the oversized **Drop Zone** (generous magnetic snap pulls nearby releases smoothly into place; partial drops released outside the **Drop Zone** glide gently back to their starting slot with zero error sound).
     - **Tap-wiggle hint:** If the child taps an uncounted prop instead of dragging it, the prop performs a playful directional wiggle/bounce toward the **Drop Zone** as a gentle visual hint to drag it in — without incrementing the count and with zero error sound.
     - Each prop dropped into the **Drop Zone** settles neatly inside the container, plays `activityCountPop` + spoken atomic number (`"1"`, `"2"`…), and increments the live written numeral.
     - Tapping an **already-counted** prop inside the **Drop Zone** plays a gentle tactile bounce and soft pop without incrementing (preserving [Right and wrong feedback design for a 3-year-old](./03-right-wrong-feedback-for-age-3.md)).
     - Dropping the `N`-th prop locks inputs, plays the warm celebration (container hop + golden glow + sparkles + `activityCorrectChime` + short warm affirmation), and auto-advances ~0.8–1.0s post-voice.
     - Active drags and drops reset the ~15s scheduled **Wind-Down** grace-window inactivity timer (per [Quiet Mode and Wind-Down behavior inside Activities](./05-quiet-mode-and-wind-down-in-activities.md)).

### 2. Manual Prompt Replay Ergonomics
- **Top-center pulsing Speaker button:** Place an icon-only single-tap Speaker button at **top-center** of every **Activity** stage — cleanly clear of top-left `HomeHoldButton` (`0.8s` hold) and top-right `ParentGateButton` (`3s` hold) in `lib/ui/playbox_app.dart`, and away from bottom-edge palm resting zones.
- **Visual discoverability & behavior:** The Speaker button animates soft radiating sound waves whenever the **Prompt** voice is speaking so a non-reading 3-year-old learns its meaning visually. Single-tapping it during an active **Prompt** immediately replays the current **Prompt** via single-channel `VoicePort` cutover (staying audible at ~65% under **Quiet Mode**). It is hidden or non-interactive during celebration input-lock and **Wind-Down** sleep.

### 3. Round Pacing & Lightweight Celebrations
- **Short 5-prompt mini-rounds:** Every **Activity** flows in continuous sets of **5 Prompts**. Prompts 1–4 use the standard warm celebration and ~0.8–1.0s post-voice auto-advance. Completing the 5th **Prompt** plays a brief, extra-warm **mini-round finale** (gentle star/prop shower + cheerful `activityRoundFinaleChime` SFX, visually toned down and ~65% volume-attenuated in **Quiet Mode**; zero scores, zero star meters, zero "Play Again" menus), then smoothly transitions into the next 5-prompt set.
- **Wind-Down interaction:** If a scheduled **Wind-Down** timer expires during Prompt 5, the child finishes Prompt 5 and its finale before dimming smoothly to the sleeping night stage.

### 4. Prompt Sampling, Distractors & Prop Variety
- **Shuffle-bag target sampling:** Draw targets from a shuffled bag covering the active set (all 26 letters for **Letter Find**; `1–5` or `1–10` for **Number Find** and **Count Play**), reshuffling when exhausted and preventing back-to-back repeats across reshuffles (balanced exposure with zero mastery tracking or score history).
- **Mirror-safe distractors:** For **Letter Find** and **Number Find**, pick 2 distinct distractors from the remaining active set while avoiding notorious mirror-image pairs on the same 3-tile screen (`b/d`, `p/q`, `M/W`, `6/9`).
- **Rotating Playbox props & Drop Zones:** In **Count Play**, rotate familiar Playbox-style countable props (e.g., wooden blocks, traffic cones, stars, mini fire trucks, apples) and **Drop Zone** containers (e.g., dump truck bed, woven basket, toy crate) across **Prompts** to keep counting fresh and cohesive with Playbox's **Worlds**.

### 5. Domain Modeling & Downstream Impact
- **`GLOSSARY.md` updated inline:** Updated **Activity** to cite **Letter Find**, **Number Find**, and **Count Play**, and added **Prompt**, **Choice Tile**, and **Drop Zone** to mirror **Toy** and **Hotspot**.
- **Unblocks:**
  - [Home Hub navigation for Worlds and Activities](./08-home-hub-navigation-for-worlds-and-activities.md) (5 peer destinations: 2 **Worlds** + 3 **Activities**).
  - [Rendering architecture for Activities (Flame canvas vs Flutter widgets)](./09-activity-rendering-architecture.md) (2 tap-tile **Activities** + 1 pure-drag **Drop Zone** **Activity** with 6–10 prop 2×5 grid and magnetic snap).
- **Fog graduated / cleared:**
  - Cleared *Round pacing and lightweight celebrations* (resolved above) and *prompt replay ergonomics* (resolved above).
  - Graduated [Activity feel-test prototype (Count Play drag & Letter Find pacing)](./11-activity-feel-test-prototype.md) (`Type: prototype`, blocked on `09`).
  - Graduated [Typography and 26-item US-phonics anchor-icon catalog](./12-typography-and-anchor-icon-catalog.md) (`Type: grilling`, blocked on `09`).
- **Audio note for `06`:** Add soft `activityRoundFinaleChime` (`SoundIntensity.standard`) to `SoundCue` for the 5-prompt finale; zero additional voice clips required.
