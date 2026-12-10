---
date: 2026-12-09
topic: fire-station-redesign
---

# Fire Station Redesign: Steady Spray, Busy Town, Hotspots and Rescues

## What We're Building

The Fire Station World becomes one busy, fixed-screen town. The child sprays a steady stream of water by dragging, taps the Fire Truck and the station for distinct reactions, and taps things in trouble to send the truck on rescues. Source: backlog issue 03, `.scratch/playbox-backlog/issues/03-fire-station-redesign.md` in the main checkout.

This work starts **after Phase 3 is finished**, including ticket 04's Fire Station restyle. The redesign then rebuilds that restyled scene. Phase 3 spec line 22 ("All existing Tap/Drag/Hotspot behaviors intact") applies to Phase 3 only. This redesign deliberately changes those behaviours, as listed below.

The redesign also builds a **narrow shared core** that the Dig Site redesign (backlog issue 04) can reuse:

- tappable Hotspots with light reactions;
- ambient movers;
- a "send a Toy to a target to do a job" sequence.

## Why This Approach

Three delivery approaches were considered:

- **A. Ordered slices on the existing Fire Station.** Recommended at first as the simplest option.
- **B. A parallel rebuild, swapped in at the end.** Rejected: one large, late playtest, and two versions to maintain.
- **C. A shared framework (chosen).** The user chose it over A. Issue 04 supports the choice: the Dig Site redesign wants the same shapes. It has one large location and many tap-reactive Hotspots. It also has tap-a-spot jobs: tapping a dig spot moves the excavator there for a dig cycle, and tapping an item sends the crane to pick it up and place it.

C is kept **narrow** so it doesn't lock in the Dig Site's unsettled questions (panning, the crane's two-tap flow). Only the three pieces above are shared. They are designed against both issues 03 and 04, but built with the Fire Station first. Rescue-specific and spray-specific logic stays in the Fire Station.

## Key Decisions

### Spray

- **Steady stream to the finger.**
  - **Drag:** one continuous water arc runs from the truck's nozzle to the fingertip. It stays visible while the finger is down and bends as the finger moves.
  - **Tap:** a tap on empty space gives a short burst, as today.
  - **Why:** dragging already sprays (`handleDragUpdate`, `lib/controllers/fire_station_controller.dart:222`), but it doesn't behave like a held hose:
    - There is one arc that each move re-aims (`showStream`, `lib/flame/fire_station_game.dart:388`). It fades 0.26s after the last move (`_streamLifespan`, line 385), so a finger held still loses its stream.
    - Each move also spawns a new particle burst (`fire_station_game.dart:178-186`).
    - Drag points over the truck are dropped (`fire_station_controller.dart:223`).
- **The tap-reacts / drag-sprays rule.**
  - A quick tap on a Hotspot plays that Hotspot's reaction.
  - A tap on empty space sprays a burst.
  - A drag always becomes a stream, even if it starts on a Hotspot or on the truck. The Hotspot's reaction gives way to the stream. Exactly how is under Open Questions: "When a Hotspot reacts".
  - This replaces today's rule, which ignores a drag that starts on the truck until the finger leaves it (`_truckOriginPointers`, `fire_station_game.dart:139-147`).
  - **Why:** in play, the child drags to spray. In a busy town, a "Hotspot always wins" rule would make many drags do nothing.
- **Default (to confirm):** the water comes from wherever the truck is. When the truck drives to a rescue, the nozzle moves with it.

### Town

- **One busy fixed screen, no panning.**
  - **Layout:** the station on one side, 2–3 buildings, a street with passing traffic, trees, people and drifting clouds.
  - **Why:** every World is a fixed 1366×1024 canvas (`createWorldStageCamera`, `lib/flame/world_stage_primitives.dart:38`). Drag is the spray gesture, so the child can't drag to pan. And nothing ever happens off-screen.
- **Ambient life has light reactions.** Every moving thing reacts to a tap: a car beeps, a person waves, a cloud puffs. None of them starts a bigger event.

### Truck and Station Hotspots

- **The Fire Truck grows to about 1.5–2× its current 260×154 size.** It gets three generous tap zones:
  - **Ladder:** raises and lowers. Rescues reuse this motion.
  - **Cab:** honks the horn. The siren is muted in Quiet Mode, so the honk keeps a sound that still plays.
  - **Beacon:** lights and siren.
- **Every tap near the truck reacts.** A tap counts if it lands near a zone. A tap that misses every zone gets the nearest zone's reaction, so no tap on the truck does nothing.
- **Bay doors:** tap the station doors and they open. The truck rolls out to the street and back in.
- **A Dalmatian or a firefighter** at the station waves, barks or wags when tapped.
- **The hydrant** bursts with water when tapped. It is a Hotspot, not a rescue. The `hydrantSplash` cue already exists.

### Rescues and Pacing

- **First rescues:**
  - **Cat in a tree:** the truck drives over, raises the ladder and brings the cat down. The `catMeow` cue already exists.
  - **Kite or balloon stuck in a tree or on a pole:** the ladder fetches it and hands it back to a waiting kid.
  - **Window flower-box fire:** an upstairs fire. The truck drives over and raises its ladder, and the child sprays the fire out. Whether spraying from the ground also works is an open question.
- **No fail states.** A rescue always completes.
- **A rescue owns the scene while it runs.**
  - The truck Hotspots and the bay doors only wiggle. There is only one rescue at a time, so no other rescue target is waiting.
  - Spraying and ambient taps still work.
  - **Why:** this is the simplest rule a toddler can't break. It was chosen over queuing or redirecting the truck.
- **Pacing:**
  - At most 2 fires at once. Today the limit is 3, with waves (`controller:92-120`).
  - One rescue waits somewhere in the town, apart from a short pause between rescues.
  - When a rescue is done, a different one appears after that pause.
  - **Why:** the screen stays calm, there is always something to do, and nothing nags.

### Delivery

- **The shared core is built with the Fire Station first.** Proposed ticket order, each one playtestable:
  1. **Steady stream and the tap/drag rule.** This is Fire Station-only and needs no framework, so it can ship first.
  2. **Shared core: Hotspots and ambient movers.** Plus the busy town layout and the bigger truck.
  3. **Truck and station Hotspots:** bay doors and roll-out, ladder, horn/lights split, Dalmatian or firefighter, hydrant.
  4. **Shared core: the Toy job sequence.** Proven with the cat rescue.
  5. **Kite and window flower-box fire rescues.**

### Defaults (not discussed; confirm at plan time)

- **Wind-Down:**
  - The town goes to night.
  - The truck drives home and sleeps in the station.
  - A running rescue finishes quickly first.
  - Ambient movers stop.
  - Fires and rescue targets clear, as fires do today (`controller:419-437`).
- **Quiet Mode:** the siren stays muted (`loudAlert`). Horn, bark and the other new cues play at `standard` intensity.
- **Sounds:** reuse the existing cues where they fit:
  - `cloudPuff` for clouds;
  - `trafficConeBeep` as a possible stand-in for the car beep;
  - `catMeow` and `hydrantSplash`.

  New sounds are likely for the horn, bay doors, ladder, bark and kite.

## Open Questions

- **Rive contract.** The truck gains new motion: ladder up and down, drive and roll-out, lights, honk. `RiveActorContract.fireTruck` has only `isSleeping`, `isReacting` and `bounce` (`lib/ports/rive_actor_port.dart:63`). Do we build fallback-first and extend the contract and `fire_truck.riv` later, or extend them in the same tickets?
- **Window fire.**
  - With the ladder up, does the stream come from the ladder tip or from the truck's nozzle?
  - Can the child also put the fire out from the ground before the ladder is up? If not, how does that fit "no fail states"?
- **When a Hotspot reacts.** Today a tap reacts on finger-down (`fire_station_game.dart:135`). Under "tap reacts, drag sprays", a drag that starts on a Hotspot must not react. Do Hotspots wait for lift-off or a small movement threshold, at some cost to the issue's "immediate" feedback? Or do they react on finger-down and stop if the touch becomes a drag?
- **Celebration.** Today, 5 extinguished fires trigger a wave celebration. Does it stay, move to rescue completions, or both?
- **Target density.** The screen now holds:
  - station doors, three truck zones, the Dalmatian or firefighter, and the hydrant;
  - a rescue target and up to 2 fires;
  - cars, people and clouds.

  All of that must stay clear of the Home button (top-left) and the Parent Gate (top-right). What minimum target size and spacing apply? Can traffic move under the fires?
- **Station Hotspots during a rescue.** Do the Dalmatian or firefighter and the hydrant keep their normal reactions, or only wiggle?
- **Window fire and the fire cap.** Does the window fire count toward the limit of 2 fires?
- **Truck zone edge.** How far does "near the truck" reach before a tap counts as a spray tap instead?
- **Truck vs traffic.** When the truck drives along the street, do the cars stop, pull aside, or does the truck use its own lane?
- **Glossary.** Add these terms to `GLOSSARY.md`:
  - **Rescue**;
  - a name for the shared "Toy goes to a target and does a job" sequence ("Job" is a candidate);
  - a name for ambient movers.
- **Shared core API.** Which shape fits both the Fire Station rescues and the Dig Site's dig and crane jobs? Plan this against issue 04's open questions without settling them.
