# 03: Fire Station World sandbox

**What to build:** Implement the complete **Fire Station** **World** on the shared data-driven sandbox engine so a 3-year-old can freely play with three **Toys** (**Fire Truck**, **Water Hose**, **Ladder**) and three **Hotspots** (**Popup Flames**, **Cat in Tree**, **Fire Hydrant**). Dragged **Toys** stay where placed inside clamped bounds, **Toy**-to-**Hotspot** pairings trigger forgiving proximity reactions and Flame particle/tween animations, extinguished flames and rescued cats auto-reset after a short cooldown for endless play, **Quiet Mode** silences sirens, and **Wind-Down** puts the station to sleep.

**Blocked by:** 02: Parent Gate, Parent Corner, Quiet Mode, and Wind-Down persistence

**Status:** ready-for-agent

- [ ] **Fire Truck** drags smoothly within scene bounds, stays where dropped, and flashes lights + plays a siren when tapped (siren muted in **Quiet Mode**).
- [ ] Dragging **Water Hose** near **Popup Flames** sprays water particles, extinguishes the flames with positive feedback, and respawns flames after a short cooldown.
- [ ] Raising or dragging **Ladder** to **Cat in Tree** triggers the cat climbing down safely with a happy meow, then resetting back into the tree after a short cooldown.
- [ ] Tapping **Fire Hydrant** triggers a bounce animation and playful water splash.
- [ ] During **Wind-Down**, **Fire Station** dims to night and tapping/dragging **Toys** triggers gentle sleepy/yawn feedback instead of loud sirens or active rescues.
- [ ] Pure Dart `WorldController` tests verify boundary clamping, flame extinguish/cooldown reset, cat rescue/cooldown reset, **Quiet Mode** siren suppression, and **Wind-Down** sleep state.
