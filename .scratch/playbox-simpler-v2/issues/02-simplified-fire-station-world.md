# 02: Simplified Fire Station — pop-up fires, tap/drag water spray, wave celebration, and Wind-Down

**What to build:** Replace the v1 **Fire Station** sandbox with an immediate, clutter-free pop-up fire **World**: an anchored Fire Truck on the lower-left automatically arcs a curved water stream toward wherever the child taps or drags, sizzling out animated glowing fires across clear scenic spots with steam and sparkles, splashing empty-space taps so no touch feels dead, celebrating every 5th extinguished fire before starting the next wave, and sleeping calmly during **Wind-Down**.

**Blocked by:** 01: Extract shared Flame stage primitives and World stage routing seam

**Status:** resolved

- [x] Entering **Fire Station** from the **Home Hub** displays the Fire Station backdrop, the anchored Fire Truck on the lower-left, and 2–3 active animated glowing pop-up fires positioned across 6 scenic spots clear of the top-left Home button, top-right **Parent Gate**, and Fire Truck—with the separate water hose, ladder, cat-in-tree, and fire hydrant removed.
- [x] Tapping on or near an active fire (generous ~130 virtual-unit hit radius) shoots a water stream from the Fire Truck nozzle to the touch point, extinguishes that fire immediately with steam/sparkle particles, and plays water-spray audio scaled by **Master Volume**.
- [x] Dragging a finger across the canvas continuously sprays water from the Fire Truck nozzle, extinguishes any active fires crossed along the path, and rate-limits continuous water-spray audio (~250ms) so dragging feels smooth without audio spam.
- [x] Tapping empty space still sprays a water stream from the Fire Truck and emits a playful splash burst so there are zero dead taps.
- [x] Extinguishing a fire gently spawns a replacement fire (~1.0s later) at an open scenic slot until 5 fires are extinguished in the wave; on the 5th extinguish, remaining fires clear, a ~1.2s celebratory water-fountain/sparkle burst plays (respecting **Quiet Mode**), and a fresh wave of 2–3 fires spawns.
- [x] Tapping the anchored Fire Truck triggers a bounce, flashing emergency lights, and siren audio tagged as a loud alert (silenced in **Quiet Mode**, scaled by **Master Volume**).
- [x] Simultaneous multi-touch or a resting palm elsewhere on the canvas does not block tapping or sweeping fires, and holding the top-left Home button for 0.8 seconds still returns to the **Home Hub**.
- [x] Entering **Wind-Down** hides/extinguishes active fires, dims the sky and ground to starry night, dims the Fire Truck to sleep, and turns any tap into alternating gentle yawn/chime cues with rising Zzz particles; tapping "Wake Up" in **Parent Corner** cleanly restores active pop-up fires.
- [x] Dedicated pure-Dart controller unit tests (using fake clock, recording audio port, parent settings, and seeded random selection) and end-to-end `PlayboxApp` widget tests pass alongside a clean static analysis check.

## Comments

- Resolved on `feat/playbox-simpler-v2` via `ecd4f77` (and Quiet Mode end-to-end test + code-review refinements in `87e4cd1`).
