# Home Hub navigation for Worlds and Activities

Type: grilling
Status: resolved
Blocked by: 01, 07

## Question

`HomeHubView` (`lib/ui/home_hub_view.dart`) currently renders a single horizontal row of large picture cards for v1's two **Worlds**. Given that [Activity theming and relationship to Worlds](./01-activity-theming-and-world-relationship.md) establishes **Activities** as peer destinations on the **Home Hub** (already updated in `GLOSSARY.md`) and given the lineup selected in [Concrete v2 Activity lineup and interaction loops](./07-v2-activity-lineup-and-core-loops.md), how should a non-reading 3-year-old visually distinguish and launch both **Worlds** and **Activities** without text labels, confusing menus, or shrinking touch targets too small?

## Answer

### 1. Two-Row Static Layout & Proportions (Zero Scrolling, Zero Mode Tabs)
- **All 5 peer destinations visible at once:** `HomeHubView` (`lib/ui/home_hub_view.dart`) lays out all 5 destinations in **two static centered rows** on landscape iPads (`1024×768` through `1366×1024`) with zero scrolling and zero mode-switcher tabs:
  - **Top row — 2 Worlds:** Fire Station and Dig Site, allowed to expand slightly wider/larger than the bottom-row **Activity** cards while maintaining generous margins.
  - **Bottom row — 3 Activities:** **Letter Find**, **Number Find**, and **Count Play**, keeping every touch target huge (~290×230pt+ even on 1024×768 iPads) with generous gutters between cards for coarse age-3 motor control and palm tolerance.
- **Row separation:** Separate the **Worlds** row and **Activities** row with **generous vertical whitespace only** (no text headers, no divider lines), letting the spatial grouping and card styling communicate the two play families naturally.
- **Parent Gate clearance:** Reserve top safe-area / corner clearance so the top-right `ParentGateButton` (56×56 at `top: 16, right: 16` inside `SafeArea` in `lib/ui/playbox_app.dart`) never crowds or overlaps the right-hand **World** card on `1024×768` iPads.

### 2. Visual Distinction Between Worlds and Activities (Zero Text Labels)
- **World cards (v1 scenic horizon style preserved):** Retain the two-tone `skyColor / groundColor` horizon split (`stops: [0.68, 0.68]`), crisp `6px` white border, soft elevation shadow, and centered circular scene badge (`home_fire_station.png`, `home_dig_site.png`).
- **Activity cards (clean pastel tile style):** Use warm, solid/soft-pastel card backdrops (mirroring the clean, uncluttered stages chosen in [Activity theming and relationship to Worlds](./01-activity-theming-and-world-relationship.md)) framed with the same chunky rounded corners (`borderRadius: 36`), crisp white border, and soft elevation shadow — giving **Activities** an unmistakable visual family next to scenic **Worlds** with zero instructional text labels.

### 3. Iconic Artwork for the 3 Activities
Each **Activity** card uses a concrete stage-matched visual metaphor so a non-reading 3-year-old immediately tells all three apart (especially **Number Find** vs. **Count Play**):
1. **Letter Find:** Playful colorful **`A B C`** letter tiles. This artwork stays **static** as an unchanging visual landmark on the **Home Hub** regardless of the **Parent Corner** Letter Case setting (`Uppercase` / `Aa` pairs / `Lowercase`).
2. **Number Find:** Playful colorful **`1 2 3`** numeral tiles, visually echoing **Letter Find**'s tile family.
3. **Count Play:** Three familiar Playbox props (e.g., bright stars or wooden blocks) hopping into an illustrated **Drop Zone** container (such as a dump truck bed or woven basket) — conveying "move & count toys" with zero numeral confusion against **Number Find**.

### 4. Wind-Down Appearance, Tap Ergonomics & Accessibility
- **Calm twilight Home Hub during Wind-Down:** Pass `windDownActive` from `ParentSettingsController` into `HomeHubView`. When **Wind-Down** is active, softly dim the **Home Hub** backdrop from warm cream `#FFF8E7` to a calm starry evening/twilight palette with a subtle moon accent (and gently softened card brightness) so bedtime is immediately visible before the child taps anything. All 5 cards remain tappable and enter straight into their sleeping night stages (playing `windDownChime` per [Quiet Mode and Wind-Down behavior inside Activities](./05-quiet-mode-and-wind-down-in-activities.md)).
- **Single-tap launch & multi-touch guard:** Preserve instant single-tap entry on all 5 cards (zero extra "Play" confirmation screens, per `GLOSSARY.md`) with gentle tactile press feedback and a single-launch navigation guard so simultaneous palm + finger touches across two cards never trigger duplicate entry sounds or double navigation.
- **Accessibility:** Mirror v1's `Semantics(button: true, label: ...)` pattern across all 5 cards (`'Fire Station'`, `'Dig Site'`, `'Letter Find'`, `'Number Find'`, `'Count Play'`).

### 5. Domain Modeling & Downstream Notes
- **Glossary:** Updated **Wind-Down** in `GLOSSARY.md` to include the **Home Hub** dimming to a calm evening palette. **Home Hub** already matches without changes.
- **ADR check:** No ADR needed — `HomeHubView` is a single isolated Flutter widget, easy to revise later, and visually self-explanatory without hidden trade-offs.
- **Cross-ticket alignment:** Noted **Home Hub** twilight dimming in [Quiet Mode and Wind-Down behavior inside Activities](./05-quiet-mode-and-wind-down-in-activities.md) and shared typography/prop art cohesion in [Typography and 26-item US-phonics anchor-icon catalog](./12-typography-and-anchor-icon-catalog.md).

## Comments

- **2026-12-06 (Unblocked):** [Concrete v2 Activity lineup and interaction loops](./07-v2-activity-lineup-and-core-loops.md) is now resolved. The **Home Hub** hosts **5 peer destinations**: 2 **Worlds** (Fire Station, Dig Site) and 3 **Activities** (**Letter Find**, **Number Find**, **Count Play**).
