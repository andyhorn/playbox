# 04 — Dig Site (construction) redesign: large interactive site with tap-reactive vehicles & equipment

Status: ready-for-human
Type: feature (redesign)

## Goal
Turn the construction game (Dig Site, `construction_game.dart`) into one large, cohesive construction location where players can interact with different vehicles, equipment, and environmental props by tapping—giving them lots of discoverable interaction points with small animations and actions rather than just moving back and forth.

## Ideas & Direction
- **One large location:** Present a rich, expansive construction site with many tap-reactive hotspots across vehicles, equipment, and props (e.g., spinning mixer drum, honking/flashing lights, lifting/lowering arms, tipping dump bed, bouncing cones/barrels, dust puffs).
- **Excavator (tap-to-dig locations):** Tapping any of several diggable spots/piles across the site moves or swings the excavator there and triggers a dig cycle (scooping dirt, particle/sound feedback, updating pile/hole state, dumping dirt into the dump-truck).
- **Crane (tap-to-move items):** Tapping an item or pick-up/drop-off location directs the crane to swing/trolley over, pick up the item (beams, crates, boulders), and place it at the target location (or load the dump-truck) with clear visual/audio feedback.
- **Dump-truck:** when full, drive to another pile and empty its bed; tap for horn/lights/tipping reactions.
- **Additional vehicles & props:** cement mixer, bulldozer/roller, signs/cones, workers/props with bite-sized animations and sound feedback.

## Open questions
- Should the single large location fit on one full screen (edge-to-edge) or support gentle panning/scrolling?
- Which vehicles/equipment and environmental props should be included in the first pass?
- **Excavator:** how many dig locations fit comfortably without cluttering touch targets for a 3-year-old, and should dug holes/piles reset or toggle?
- **Crane:** two-tap flow (tap item/source, then tap destination) vs. single-tap cycling between locations, or supporting both?
- Should any actions also support drag gestures in addition to tap-first controls?
- Likely needs splitting into tickets per machine/scene at triage.

## Comments
- Consolidated with former issues 11 (crane tap-to-move items), 12 (excavator tap-to-dig locations), and 15 (one large construction location with many tap interaction points).
- Triaged 2026-12-11: promote to epic — brainstorm and split into implementation tickets.
