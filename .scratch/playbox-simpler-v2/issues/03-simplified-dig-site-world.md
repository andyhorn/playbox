# 03: Simplified Dig Site — single-vehicle stage, top-center switcher, drive controls, and vehicle actions

**What to build:** Replace the v1 **Dig Site** sandbox with a clean, one-vehicle-at-a-time construction **World** controlled by oversized icon-only buttons: a top-center 3-vehicle picture switcher (**Excavator**, **Dump Truck**, **Crane**) clear of Home and **Parent Gate**, bottom-left press-and-hold **←** and **→** drive buttons, and one bottom-right vehicle Action button—plus direct canvas taps on the active vehicle or block tower—all hidden automatically during **Wind-Down**.

**Blocked by:** 01: Extract shared Flame stage primitives and World stage routing seam

**Status:** resolved

- [x] Entering **Dig Site** from the **Home Hub** displays the Dig Site backdrop, scenic dirt mound **Hotspots**, exactly one active vehicle **Toy** (**Excavator** by default), and oversized icon-only controls with zero text labels—removing the v1 multi-vehicle clutter, traffic cone, and cross-vehicle handoff rules.
- [x] The top-center 3-vehicle switcher displays bundled picture icons for **Excavator**, **Dump Truck**, and **Crane** clearly unobstructed by the top-left Home hold button and top-right **Parent Gate**, highlights the active vehicle, and swaps the on-stage vehicle immediately with audio feedback on one tap.
- [x] Holding the oversized bottom-left **←** or **→** drive button smoothly drives the active vehicle horizontally across the ground lane, clamps cleanly within scene edges, and flips the vehicle visually to face its direction of travel; releasing or cancelling stops driving immediately.
- [x] **Excavator** Action triggers a scoop animation, dirt-puff and rock burst ahead of the vehicle, and scoop audio anywhere on the site; scooping within generous horizontal range (~180 virtual units) of an active dirt mound **Hotspot** triggers an amplified burst and temporarily flattens that mound before it regrows after ~3 seconds.
- [x] **Dump Truck** Action runs a two-press load ↔ dump loop: pressing when empty fills the bed with visible chunky rocks with bounce, sparkles, and load audio; pressing when loaded clears the bed, tips/bounces the truck, emits a cascading dirt/rock burst, and plays rumble audio.
- [x] **Crane** Action drops a colorful block onto a vertical stack directly beneath the crane (height 1 to 4) with stack audio and sparkles; pressing Action at height 4—or tapping the stack directly on the canvas at any height ≥ 1—smashes the tower to 0 with knock audio and flying-block/sparkle particles, and switching away from Crane resets any partial stack cleanly.
- [x] Tapping the active vehicle directly on the Flame canvas triggers the same vehicle action so direct canvas taps always feel responsive.
- [x] Raw pointer handling on the drive and Action buttons allows simultaneous multi-touch (for example, holding a drive button while tapping Action or resting a palm on the screen) without cancelling movement or action triggers.
- [x] Entering **Wind-Down** hides the vehicle switcher, drive buttons, and Action button, stops any active driving, dims the scene to a starry night sky, dims the active vehicle to sleep, and turns any tap into alternating gentle yawn/chime cues with rising Zzz particles; tapping "Wake Up" in **Parent Corner** cleanly restores the controls and awake vehicle.
- [x] Dedicated pure-Dart controller unit tests (using fake clock, recording audio port, and parent settings) and end-to-end `PlayboxApp` widget tests pass alongside a clean static analysis check.

## Comments

- Resolved on `feat/playbox-simpler-v2` via `6f727d1` / `d8c352e` (and Crane hitbox / rapid-tap animation fixes + doc comments in `87e4cd1`).
