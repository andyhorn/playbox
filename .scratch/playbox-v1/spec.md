# Playbox v1 — Ad-Free Toddler Play Sandbox

Status: ready-for-agent

## Problem Statement

Commercial iPad games aimed at 3-year-olds are frequently filled with pop-up advertisements, locked paywalls, timers, and confusing text menus. Parents want a calm, safe, completely ad-free and purchase-free play environment tailored to their child's favorite themes—starting with fire trucks and construction vehicles—without risking accidental purchases, external web redirects, or frustrating fail states.

## Solution

Playbox v1 is an offline-first, landscape-only iPad application built around open-ended, tactile 2D **Worlds**. The app boots directly into an icon-only **Home Hub** showcasing two v1 **Worlds** (**Fire Station** and **Dig Site**). Inside each **World**, a 3-year-old can freely drag **Toys** and tap **Hotspots** with immediate visual and sound feedback, no timers, no fail states, and automatic **Hotspot** resets so play never hits a dead end. A **Parent Corner**, protected behind a 3-second **Parent Gate**, lets parents adjust **Master Volume**, toggle **Quiet Mode**, and manage a gentle **Wind-Down** timer that transitions the **World** to sleep instead of abruptly locking the screen.

## User Stories

1. As a 3-year-old child, I want the app to open straight into the **Home Hub** with large picture cards, so that I can start playing immediately without reading menus or waiting through onboarding.
2. As a 3-year-old child, I want tapping a **World** card on the **Home Hub** to play a signature sound (siren or backup beep) and enter that **World**, so that choosing where to play feels alive and clear.
3. As a 3-year-old child, I want the iPad app locked to landscape orientation, so that my vehicles and scenes never unexpectedly flip sideways while I hold or rest my hands on the screen.
4. As a 3-year-old child, I want to drag the **Fire Truck** across the **Fire Station** **World** and leave it wherever I drop it within the scene, so that I can park and drive it freely.
5. As a 3-year-old child, I want tapping the **Fire Truck** to flash its emergency lights and play a siren sound (when not in **Quiet Mode**), so that it feels like a real fire engine.
6. As a 3-year-old child, I want to drag the **Water Hose** nozzle over **Popup Flames** to spray water particles and put the fire out, so that I can be a firefighter.
7. As a 3-year-old child, I want **Popup Flames** to gently reappear a few seconds after being extinguished, so that I can keep putting out fires as long as I want.
8. As a 3-year-old child, I want to raise or drag the **Ladder** up to the **Cat in Tree** **Hotspot** so the cat climbs down safely with a happy meow, so that I can complete a rescue.
9. As a 3-year-old child, I want the cat to climb back into the tree after a short cooldown, so that I can repeat the rescue whenever I want.
10. As a 3-year-old child, I want tapping the **Fire Hydrant** **Hotspot** to make it bounce and burst a playful water splash, so that background objects reward my curiosity.
11. As a 3-year-old child, I want to drag the **Excavator** in the **Dig Site** **World** onto a **Dirt Mound** **Hotspot** (or tap near it) to scoop dirt and uncover hidden rocks or dinosaur bones, so that digging feels exciting and rewarding.
12. As a 3-year-old child, I want **Dirt Mounds** to refill gently after a short cooldown once cleared, so that I never run out of piles to excavate.
13. As a 3-year-old child, I want to load uncovered rocks or bones into the **Dump Truck** and tap its bed to tip them out with a rumble and bounce, so that hauling feels tactile.
14. As a 3-year-old child, I want to lift and stack up to three big blocks onto the **Block Pad** **Hotspot** using the **Crane** **Toy**, and tap the stack or crane to knock/reset them playfully, so that I can build and rebuild.
15. As a 3-year-old child, I want tapping the **Traffic Cone** **Hotspot** to make it wobble and play a friendly beep, so that even small props react to my taps.
16. As a 3-year-old child, I want generous touch targets, forgiving drag-to-target pairing zones, and multi-touch tolerance, so that resting my palm on the iPad or dragging imperfectly still works smoothly.
17. As a 3-year-old child, I want zero error buzzers, zero failure messages, and zero timers inside normal play, so that I never feel punished or stuck.
18. As a 3-year-old child, I want returning from a **World** to the **Home Hub** to require holding the top-left Home icon briefly (0.8 seconds) with a visual fill ring, so that brushing the corner with my hand does not kick me out of my game.
19. As a parent, I want zero ads, zero in-app purchases, zero analytics, and zero external web links anywhere in the app, so that my child is completely safe playing offline.
20. As a parent, I want the **Parent Corner** locked behind a 3-second continuous press-and-hold **Parent Gate** on a subtle top-right gear icon, so that my 3-year-old cannot accidentally open settings.
21. As a parent, I want to adjust **Master Volume** inside the **Parent Corner**, so that I can balance app loudness independently of system habits.
22. As a parent, I want to toggle **Quiet Mode** inside the **Parent Corner** so loud sirens and intense alerts are silenced while soft pops and chimes remain, so that my child can play calmly near bedtime or in quiet spaces.
23. As a parent, I want to start or configure a **Wind-Down** timer (for example 10, 15, or 20 minutes, or trigger it immediately) from the **Parent Corner**, so that sessions end smoothly without a meltdown.
24. As a parent, I want **Wind-Down** to dim the sky to night, show stars, park and put **Toys** to sleep, and replace loud actions with gentle yawns/lullaby chimes instead of abruptly locking the screen, so that handing back the iPad is calm.
25. As a parent, I want **Master Volume**, **Quiet Mode**, and active **Wind-Down** state to persist locally across app restarts, and for **Wind-Down** to remain sleepy until I tap "Wake Up" in the **Parent Corner** or a new calendar day starts, so that force-quitting does not bypass bedtime.

## Implementation Decisions

- **Hybrid Shell and Canvas Architecture (ADR-0001):** Keep the **Home Hub**, 0.8s Home return button, 3s **Parent Gate**, and **Parent Corner** in standard Flutter UI widgets, while rendering each **World** inside a Flame 2D `GameWidget` canvas using a fixed virtual landscape coordinate space scaled cleanly to fit iPad aspect ratios.
- **Data-Driven World Registry:** Model **Worlds**, **Toys**, and **Hotspots** via declarative theme definitions so **Fire Station** and **Dig Site** run on the same Flame sandbox engine and future **Worlds** (Dino Valley, Ocean Reef) plug in as new definitions and asset sets without duplicating engine code.
- **Decoupled Pure Dart Simulation Seam:** Keep **World** state (Toy coordinates clamped to scene bounds, Hotspot states and cooldown timers, Toy-to-Hotspot pairing triggers), **Parent Gate** hold progress, **Home** hold progress, and **Wind-Down** / **Quiet Mode** / **Master Volume** state inside pure Dart controllers that depend only on abstract edge ports (`AudioPort`, `Clock`, `SettingsStore`). Flame components and Flutter widgets observe controller state and forward user input events.
- **2D Sprite + Programmatic Effect Pipeline:** Use 2D PNG/SVG sprite assets layered in Flame combined with programmatic Flame tweens (squash-and-stretch, wheel bounce, wobble) and Flame particle effects (water droplets, dirt puffs, sparkles, sleeping Zzzs).
- **Audio Routing & Quiet Mode Filtering:** Route all sound effects through a single `AudioPort` interface backed by local bundled audio assets. Each sound event is tagged with an intensity category (`standard` vs `loud_alert`). When **Quiet Mode** is enabled, `loud_alert` sounds are suppressed (and **Wind-Down** maps Toy taps to soft yawn/chime clips), scaled by **Master Volume**.
- **Local Persistence Schema:** Store parent preferences locally via an offline key-value `SettingsStore` containing: `masterVolume` (0.0–1.0), `quietMode` (bool), `windDownActive` (bool), `windDownTargetEpochMs` (nullable int), and `windDownTriggeredDateIso` (nullable YYYY-MM-DD string for automatic new-day wake-up).
- **Offline & Kids-Safe Constraints:** Declare no network permissions, no ad or analytics dependencies, and no external URL launchers. Lock iOS device orientation configuration to landscape left and landscape right.
- **Multi-Touch & Drag Ergonomics:** Configure Flame drag and tap detectors to support simultaneous multi-touch input without cancelling active Toy drags when another finger or palm touches elsewhere on the canvas. Use generous hitbox padding and proximity thresholds when pairing a **Toy** with a **Hotspot**.

## Testing Decisions

- **Behavior-Focused Testing Strategy:** Tests verify observable external behavior and state transitions through public controller APIs and Flutter widget trees—never internal private fields, Flame internal rendering ticks, or mocked widget internals.
- **Pure Dart Controller Unit Tests:** Test `WorldController` (Toy boundary clamping, **Fire Station** rescue/extinguish pairings, **Dig Site** scoop/haul/stack pairings, Hotspot cooldown auto-resets, **Wind-Down** sleep behavior) and `ParentSettingsController` (**Master Volume** bounds, **Quiet Mode** audio filtering, **Wind-Down** countdown completion, local persistence, manual "Wake Up", and automatic new-calendar-day reset) using fake `Clock`, `AudioPort`, and in-memory `SettingsStore` doubles.
- **Flutter Widget Tests:** Test the **Home Hub** (booting directly to the two **World** tiles and launching a **World**), the 0.8-second Home return hold ring (rejecting brief accidental taps and returning after 0.8s hold), the 3-second **Parent Gate** hold (rejecting early releases and opening **Parent Corner** at 3.0s), and **Parent Corner** interactions (volume slider, **Quiet Mode** toggle, **Wind-Down** timer start, and "Wake Up" button) against real controllers with fake time/storage.
- **Prior Art:** None yet—this is a greenfield Flutter repository, so these unit and widget test suites establish the project's verification pattern.

## Out of Scope

- **Additional Worlds:** **Dino Valley** and **Ocean Reef** (saved for follow-on specs using the same engine).
- **Build-and-Wash Puzzles:** Structured 4–6 piece magnetic snap puzzles and vehicle/dino washing loops (saved for follow-on specs).
- **Parent Voice Recorder:** In-app microphone recording for custom Mom/Dad voice clips (deferred to v1.1).
- **Mix-Up Mode:** Cross-World Toy mixing toggle (deferred to v1.1).
- **App Store Release Polish:** App Store Connect metadata, screenshots, privacy nutrition labels, and formal Kids Category submission review (architecture avoids blockers now, but publishing is out of scope for v1).
- **Rigid-Body Physics:** Full 2D rigid-body physics simulation via Forge2D.

## Further Notes

- Initial v1 sprites and bundled sound effects may start as clean placeholder illustrations/synthesized SFX during tracer-bullet development and be swapped for polished 2D assets before final iPad testing with the child.
- Keep `GLOSSARY.md` terms canonical across code, specs, and tickets (**World**, **Toy**, **Hotspot**, **Home Hub**, **Parent Corner**, **Parent Gate**, **Quiet Mode**, **Wind-Down**).
