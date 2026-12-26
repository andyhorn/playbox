# Train Yard is a switch-driven yard, not a looping peek-a-boo track

Status: accepted

The Train Yard currently loops a steam engine around a closed stadium track (`TrainTrackLoop`) while animals peek from four hiding spots; tapping a spot boards the animal as a new car, and boarding 4–5 animals triggers a Parade, after which cars clear. The redesign agreed 2026-12-24 (grilled, not yet implemented or playtested) replaces that loop with a yard:

- The engine travels a main line; each of the four sidings (tunnel, station, bush, barn, reusing the existing props) is a spur off the main line with a Switch lever at its junction, and the child pulls switches and drives the engine siding to siding.
- Boarding is a consequence of arriving and stopping at a siding, not a tap-the-spot verb; cars always follow the engine.
- A Visit is a stop, not a pass-through; visiting every siding triggers the Parade as a victory lap through all four sidings, after which cars clear, animals refill, the visited set resets, and the train stops at the last siding.
- Wind-Down parks the train where it is, clears cars and animals, and resets the visited set while keeping switch settings.

Switch rules:

- Switches are spur levers, not destination selectors: any switch may be pulled while the train is stopped.
- Settings persist until pulled again.
- Several spurs may be open at once; the first open spur encountered wins.
- A spur auto-closes as the train leaves its siding.
- With every spur closed, the train loops the main line until the engine is tapped to stop it.

This model was chosen over keeping the loop, a destination-selector switch, shunting cars onto sidings, and tap-to-board, because it makes a choice meaningful with no wrong answer, keeps cause and effect legible for a 3-year-old (stop, pull, go, arrive), and reuses the engine, cars, animals, siding props, boarding hop, and Parade steam/burst systems.

Consequences:

- The track math changes from a closed stadium loop to a branching main-line-and-spurs graph.
- The entry behaviour itself is decided — moving on arrival, auto-stopping at the first stop (handoff Item 9) — but the initial spur state that makes that first stop happen, the victory-lap geometry, switch-prop appearance, and hit radii are still unconfirmed and must be settled by prototype before a spec is written.
