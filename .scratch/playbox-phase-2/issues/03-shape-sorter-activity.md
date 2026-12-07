# 03: Shape Sorter Activity — magnetic drag-to-cutout, tap hints, and gentle bounce-back

**What to build:** Build the complete **Shape Sorter** **Activity**—a bright, chunky wooden-board-style matching board presenting 3 distinct colorful shapes in a lower tray alongside 3 matching dark-outlined silhouette cutouts above, featuring generous magnetic snap-to-cutout dragging, encouraging tap-to-hint pulses on both shapes and cutouts, gentle zero-buzzer bounce-back on mismatched drops, joyful 3-of-3 board celebrations with fresh boards, resting-palm tolerance, and graceful **Wind-Down** / **Wake Up** transitions.

**Blocked by:** 01: 5-tile Home Hub, destination registry, offline voice/sprite assets, and stage routing seam

**Status:** ready-for-agent

- [ ] Opening **Shape Sorter** from the **Home Hub** presents a bright play board with 3 large, distinct, colorful shapes in a lower tray and 3 matching dark-outlined silhouette cutouts above them (dealt in a shuffled order differing from the cutout order where possible) with zero text on child-facing elements.
- [ ] The shape catalog includes 6 unmistakable toddler shapes—circle, square, triangle, star, heart, and diamond—with distinct high-contrast colors.
- [ ] Grabbing and dragging a shape from the tray scales it up slightly under the child's finger and follows the finger smoothly across the board; releasing or dragging the shape within a generous magnetic snap radius (~140 virtual units) of its matching cutout immediately snaps it snugly into place with a sparkle burst and cheerful chime.
- [ ] Tapping a shape in the tray without dragging gently bounces the shape and visibly pulses/glows its matching cutout above; tapping an unfilled cutout directly gently pulses its matching shape in the tray so there are zero dead touches.
- [ ] Dropping a shape far from its matching cutout—or over a different shape's cutout—smoothly bounces it back to its tray spot with a soft playful pop and zero error buzzers or red X marks.
- [ ] Matching all 3 shapes triggers a brief cheerful celebration burst and chime (~1.2 seconds) before smoothly dealing a fresh board of 3 newly shuffled shapes with no menus or scores.
- [ ] Raw pointer tracking keeps an active shape drag uninterrupted when a palm or second finger rests elsewhere on the iPad.
- [ ] Entering **Wind-Down** lets an in-progress shape drag finish (or transitions immediately if idle between drags), then dims the scene to starry night with paused **Prompts** where any tap plays alternating gentle yawns/chimes with rising Zzzs; tapping "Wake Up" in **Parent Corner** cleanly restores the bright interactive board.
- [ ] Pure-Dart controller unit tests and end-to-end `PlayboxApp` flow tests cover 6-shape board generation, magnetic snap detection, tap-to-hint pulses, wrong-slot bounce-back with zero buzzers, 3-of-3 board completion and fresh deal, resting-palm tolerance, **Wind-Down** finishing active drag & **Wake Up**, and 0.8-second Home hold; `fvm flutter analyze` and `fvm flutter test` pass with zero issues.
