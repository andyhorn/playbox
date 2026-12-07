# Playbox v2 (Phase 1) — Simplified Fire Station & Dig Site Worlds

Status: resolved

## Problem Statement

Playtesting Playbox v1 with the target family showed that the v1 open-ended sandboxes were too complex and confusing even for an adult. Placing multiple draggable **Toys** and fixed **Hotspots** on the same scene with hidden multi-step pairing rules—such as dragging a separate water hose instead of the fire truck to flames, dragging and tapping a ladder to rescue a cat, or digging with an excavator before repeatedly dragging a dump truck back and forth—caused dead taps, frustration, and guesswork rather than effortless play for a 3-year-old.

## Solution

Rework both existing **Worlds** (**Fire Station** and **Dig Site**) into ultra-simple, single-focus play loops using Playbox's existing bundled artwork and sound effects, while keeping the icon-only **Home Hub**, 0.8-second Home return hold, 3-second **Parent Gate**, **Parent Corner**, **Quiet Mode**, and **Wind-Down** intact:

- **Fire Station** becomes a focused pop-up fire game: the Fire Truck stays anchored on the lower-left and automatically arcs a water stream toward wherever the child taps or drags a finger. Animated little fires pop up across clear scenic spots; touching or sweeping water across a fire sizzles it out with steam and sparkles, tapping empty space still sprays a playful splash, and extinguishing 5 fires triggers a cheerful celebration before the next wave pops up. The separate hose, ladder, cat-in-tree, and hydrant clutter are removed.
- **Dig Site** becomes a clean, one-vehicle-at-a-time construction experience: only one active vehicle **Toy** (**Excavator**, **Dump Truck**, or **Crane**) appears on stage at once, selected via an oversized icon-only 3-vehicle switcher centered at the top (clear of the top-left Home button and top-right **Parent Gate**). Giant bottom-left **←** and **→** hold buttons smoothly drive the vehicle across the site, and one giant bottom-right Action button triggers a big, immediate, vehicle-specific mechanic (digging dirt, 2-step load/dump rocks, or stacking and smashing blocks). Direct taps on the vehicle or block tower also respond immediately so there are zero dead touches.

## User Stories

1. As a 3-year-old child, I want **Fire Station** to open to a clean scene with just the Fire Truck and bright popping fires (without a separate hose, ladder, or cat puzzle), so that I immediately know what to do without guessing.
2. As a 3-year-old child, I want 2 to 3 animated, gently pulsing fires visible across clear scenic spots in **Fire Station** (well away from the top-left Home button, top-right **Parent Gate**, and the Fire Truck), so that I always have obvious targets to tap.
3. As a 3-year-old child, I want tapping a pop-up fire to immediately shoot a big curved stream of water from the Fire Truck right onto that fire, so that putting out fires feels instant and magical.
4. As a 3-year-old child, I want putting water on a fire to sizzle it out with steam puffs, sparkles, and a water-spray sound, so that every extinguish feels rewarding.
5. As a 3-year-old child, I want dragging my finger across the **Fire Station** scene to continuously sweep the Fire Truck's water stream and extinguish any fires I cross, so that both tapping and swiping work effortlessly.
6. As a 3-year-old child, I want tapping empty space in **Fire Station** to still spray water from the Fire Truck and make a small splash there, so that no tap ever feels broken or unresponsive.
7. As a 3-year-old child, I want new fires to pop up gently after I put fires out, so that the fun keeps going smoothly without me having to reset anything.
8. As a 3-year-old child, I want extinguishing 5 fires to trigger a brief celebratory water-fountain and sparkle burst before the next wave of fires pops up, so that play has a joyful rhythm without scores or menus.
9. As a 3-year-old child, I want tapping the Fire Truck itself to bounce it, flash its lights, and play its siren (when not in **Quiet Mode**), so that the truck still feels alive when I poke it.
10. As a 3-year-old child, I want **Dig Site** to show only one construction vehicle **Toy** at a time (starting with the **Excavator**), so that the scene is uncluttered and easy to understand.
11. As a 3-year-old child, I want three large, icon-only vehicle picture buttons (**Excavator**, **Dump Truck**, **Crane**) centered along the top of **Dig Site** (clear of the top-left Home button and top-right **Parent Gate**), so that I can switch vehicles with one tap without reading.
12. As a 3-year-old child, I want the active vehicle button in the top switcher to look clearly highlighted, and switching vehicles to swap the vehicle onto the site with a welcoming sound, so that I always see which truck I am driving.
13. As a 3-year-old child, I want giant **←** and **→** buttons in the bottom-left of **Dig Site** that smoothly drive my active vehicle left or right while I hold them, turning the vehicle to face the direction it moves and stopping cleanly at the edges of the site, so that driving feels simple and predictable.
14. As a 3-year-old child, I want one giant Action button in the bottom-right of **Dig Site** with a clear icon for my current vehicle, so that I always know which button makes my truck do its big trick.
15. As a 3-year-old child, I want pressing the Action button with the **Excavator** to scoop right in front of it with a burst of dirt puffs, rocks, and digging sound—even when I am away from a mound—so that pressing the button always does something fun.
16. As a 3-year-old child, I want scooping near a scenic dirt mound **Hotspot** with the **Excavator** to launch an extra-big treasure/dirt burst and gently flatten the mound before it regrows a few seconds later, so that driving to dirt piles feels extra rewarding.
17. As a 3-year-old child, I want pressing the Action button once with the **Dump Truck** to fill its bed with visible chunky rocks (with a bounce and load sound), and pressing it again to tip the bed and dump a cascading pile of rocks (with a rumble sound), so that hauling and dumping is a dead-simple two-press loop.
18. As a 3-year-old child, I want pressing the Action button with the **Crane** to drop a bright chunky block underneath it onto a growing stack (1, 2, 3, then 4 blocks high) with a stacking sound and bounce, so that building a tower is effortless.
19. As a 3-year-old child, I want pressing the Action button once the **Crane** tower reaches 4 blocks—or tapping the stacked blocks directly on the canvas at any height—to smash the whole tower crashing down with flying sparks and a knock sound, so that knocking blocks down is as fun as stacking them.
20. As a 3-year-old child, I want tapping the active vehicle directly on the **Dig Site** canvas to also trigger its signature action, so that touching the truck itself always gets an immediate response.
21. As a 3-year-old child, I want resting my palm on the iPad or holding a drive button while tapping the Action button to work smoothly without cancelling my input, so that toddler hand posture never fights the controls.
22. As a 3-year-old child, I want zero text labels on play controls, zero error buzzers, zero failure states, and zero countdown timers during normal play, so that every interaction feels safe and encouraging.
23. As a 3-year-old child, I want returning to the **Home Hub** from either reworked **World** to keep requiring the 0.8-second press-and-hold on the top-left Home ring, so that accidental corner brushes do not exit play.
24. As a parent, I want **Quiet Mode** to continue silencing loud alerts (such as the Fire Truck siren and Fire Station entry siren) while keeping gentle water splashes, digging/dumping/stacking effects, and chimes scaled by **Master Volume**, so that play stays calm when needed.
25. As a parent, I want **Wind-Down** inside **Fire Station** to hide/extinguish active fires, dim the scene to a starry night sky, put the Fire Truck to sleep, and turn any tap into gentle yawns/chimes and rising Zzzs, so that bedtime transitions stay calm.
26. As a parent, I want **Wind-Down** inside **Dig Site** to hide the drive, Action, and vehicle-switcher controls, dim the scene to a starry night sky, put the active vehicle to sleep, and turn any tap into gentle yawns/chimes and rising Zzzs, so that bedtime transitions stay calm.
27. As a parent, I want tapping "Wake Up" in the **Parent Corner** (or starting a new calendar day) to cleanly restore pop-up fires in **Fire Station** and restore the construction controls and awake vehicle in **Dig Site**, so that the app resumes cleanly without a restart.
28. As a parent, I want the 3-second **Parent Gate** in the top-right corner to remain unobstructed and functional across **Home Hub** and both reworked **Worlds**, so that I can always reach **Parent Corner** without my child opening it by accident.

## Implementation Decisions

- **Hybrid Shell and Canvas Architecture (ADR-0001):** Keep the **Home Hub**, 0.8-second Home hold button, 3-second **Parent Gate**, **Parent Corner**, and **Dig Site**'s child-facing button overlays in standard Flutter widgets, while rendering both **Worlds** on Flame 2D `GameWidget` canvases at the fixed `1366×1024` virtual landscape resolution.
- **Dedicated Pure-Dart World Controllers:** Retire the v1 generic multi-**Toy** proximity-pairing simulation for **Fire Station** and **Dig Site** in favor of two focused, pure-Dart `ChangeNotifier` controllers:
  - A **Fire Station** controller managing the anchored Fire Truck reaction state, 6 scenic pop-up fire slots (2–3 active at a time), wave extinguish progress (target of 5 fires per wave), wave celebration state, spray/splash/extinguish effect stream events, drag-spray audio rate-limiting (~250ms), and **Wind-Down** sleep state. Accepts `AudioPort`, `Clock`, `ParentSettingsController`, and an injectable `Random` for deterministic fire-slot selection.
  - A **Construction** controller managing the active vehicle selection (`excavator`, `dumpTruck`, `crane`), horizontal vehicle position clamped within safe road bounds, facing direction (left/right), continuous drive velocity during button hold, Excavator dig reaction + scenic dirt mound **Hotspot** states/regrow cooldown (~3s), Dump Truck 2-state loaded flag (empty ↔ loaded), Crane block-stack height (0–4) + stack position, visual effect stream events, and **Wind-Down** sleep state. Accepts `AudioPort`, `Clock`, and `ParentSettingsController`.
- **World Stage Routing:** Update the stage host widget so entering **Fire Station** mounts the **Fire Station** controller and Flame game (plus the 0.8-second Home hold button), and entering **Dig Site** mounts the **Construction** controller, Flame game, 0.8-second Home hold button, and the oversized **Dig Site** Flutter control overlay (automatically hidden while **Wind-Down** sleep is active).
- **Fire Station Play Rules & Layout:**
  - Anchor the Fire Truck on the lower-left clear of the top-left Home button, with a fixed roof-nozzle origin for water streams.
  - Place 6 well-spaced pop-up fire slots across the firehouse and yard (none overlapping the Home button, **Parent Gate**, or Fire Truck). Spawn 2–3 active fires on entry; extinguishing a fire immediately removes it, emits a curved water stream from nozzle to touch point plus a steam/sparkle burst, plays water-spray audio, and schedules a replacement fire (~1.0s later) unless the wave target of 5 extinguished fires is reached.
  - Use a generous radial hit threshold (~130 virtual units) around active fire centers for both tap-down and drag-update pointer input so coarse toddler touches succeed easily; empty-space touches still emit a water stream and splash burst.
  - On the 5th extinguished fire in a wave, clear remaining fires, emit a ~1.2s celebration effect with cheerful chime/horn feedback (respecting **Quiet Mode**), reset the wave counter, and spawn a fresh wave of 2–3 fires.
  - Remove the separate water hose, ladder, cat-in-tree, and fire hydrant interactions from **Fire Station**.
- **Dig Site (Construction) Play Rules & Layout:**
  - Position the icon-only 3-vehicle switcher **top-center** so it stays well clear of the top-left Home hold button and top-right **Parent Gate** on all landscape aspect ratios.
  - Position two oversized **←** and **→** press-and-hold drive buttons in the **bottom-left** and one oversized circular **Action** button in the **bottom-right** using raw pointer down/up/cancel listeners so simultaneous multi-touch (holding drive while tapping Action, or resting a palm elsewhere) works reliably without gesture arena cancellation.
  - Drive the active vehicle smoothly at a toddler-friendly horizontal speed while a drive button is held, clamping within horizontal margins and flipping the vehicle sprite horizontally to face its travel direction.
  - **Excavator:** Action triggers a scoop reaction, dirt-puff/rock particle burst ahead of the vehicle, and scoop audio. Two scenic dirt mound **Hotspots** sit along the site; scooping within generous horizontal range (~180 virtual units) of an active mound triggers an extra-big burst and flattens that mound for ~3s before it regrows.
  - **Dump Truck:** Action toggles a 2-state loop—if empty, sets loaded state (rendering visible chunky rocks in the bed), bounces the truck, emits load sparkles, and plays load audio; if loaded, clears loaded state, plays tip/bounce animation, emits a cascading dirt/rock burst, and plays rumble audio.
  - **Crane:** Action increments a visible vertical stack of colorful blocks (up to 4 high) anchored beneath the crane (re-centering beneath the crane when starting from 0) with stack audio and sparkle feedback. Pressing Action when height is 4—or tapping the stack directly on the canvas when height ≥ 1—resets height to 0, plays knock audio, and emits a block-smash burst. Switching away from Crane resets any active stack cleanly.
  - Tapping the active vehicle directly on the Flame canvas invokes the same vehicle action; remove the traffic cone and multi-vehicle handoff rules.
- **Asset & Audio Reuse:** Reuse existing bundled PNG sprites (Fire Truck, pop-up flames, Excavator, Dump Truck, Crane, dirt mound, block pad, and Home Hub cards) and existing bundled `.wav` sound cues routed through the existing `RoutedAudioPort` (`Master Volume` + `Quiet Mode` filtering). Keep zero network permissions, zero ads, and zero external dependencies.

## Testing Decisions

- **Behavior-Focused Strategy:** Verify observable external behavior—controller state transitions, emitted visual effect events, routed audio cues, Flutter overlay controls, and Flame canvas interactions—never private fields or internal Flame engine details. Reuse existing edge ports (`AudioPort`, `Clock`, `SettingsStore`) with fake doubles and an injectable `Random` for deterministic fire selection.
- **Modules Tested:**
  - **End-to-end `PlayboxApp` widget suite:** Drives real **Home Hub** → **Fire Station** and **Dig Site** flows through `PlayboxApp(audio:, clock:, settings:)`, testing pop-up fire tap/drag extinguishing, empty-space splash, 5-fire wave celebration, Fire Truck tap siren + **Quiet Mode**, **Dig Site** top-center vehicle switching, press-and-hold **←**/**→** driving, Excavator dig + mound regrow, Dump Truck load ↔ dump, Crane 4-block stack + smash (via Action button and direct canvas tap), direct vehicle tap, multi-touch tolerance, **Wind-Down** sleeping/hiding controls, **Wake Up**, 0.8-second Home hold, and 3-second **Parent Gate**.
  - **Pure-Dart controller unit suites:** Dedicated unit tests for the **Fire Station** controller and **Construction** controller covering deterministic spawning/respawning, hit radii, drag audio throttling, wave cycles, vehicle bounds/facing, cooldowns, **Quiet Mode**, and **Wind-Down** transitions.
  - **Bundled asset suite:** Verifies every bundled PNG image referenced by **Home Hub**, **Fire Station**, and **Dig Site** resolves as a valid PNG and preloads cleanly into the active Flame scenes.
- **Prior Art:** Follows the existing controller unit-test pattern (`test/controllers/world_controller_test.dart`), top-level widget/Flame integration pattern (`test/ui/playbox_app_test.dart`), and bundled PNG asset test (`test/ui/sprite_assets_test.dart`).

## Out of Scope

- **Phase 2 new games from family feedback:** Shape-matching, Danny Go!-style directional movement game with strong spoken prompting, and Airplane flying (planned as follow-on specs once Phase 1 simplicity is validated with the child).
- **Letters & Numbers Activities:** Paused in `.scratch/playbox-v2-letters-numbers/` and untouched by this spec.
- **Bundled spoken voice clips / voice port:** Not needed for Phase 1; reserved for Phase 2 prompted games or Letters & Numbers.
- **New custom artwork or extra vehicles:** Phase 1 ships with the existing Fire Truck, flames, Excavator, Dump Truck, Crane, dirt mound, and block sprites.
- **Parent Corner / Home Hub redesigns or App Store release polish:** Existing **Home Hub**, **Parent Corner**, and persistence schema remain unchanged.

## Further Notes

- Keep `GLOSSARY.md` terms canonical across tickets, code, and tests (**World**, **Toy**, **Hotspot**, **Home Hub**, **Parent Corner**, **Parent Gate**, **Quiet Mode**, **Wind-Down**).
- Note that `ParentGateButton` occupies the top-right corner of the root shell, so **Dig Site**'s 3-vehicle switcher is intentionally placed **top-center** to avoid any touch collision.
- Run `fvm flutter analyze` and `fvm flutter test` as the verification gate on every slice.

## Comments

- Implemented and verified on integration branch `feat/playbox-simpler-v2` across tickets 01–04 (`1d73d67`, `ecd4f77`, `6f727d1`, `d8c352e`, `f9e0eb6`) and code-review fixes (`87e4cd1`).
