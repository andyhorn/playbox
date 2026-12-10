# 10 — Airplane Sky: allow the Airplane Toy to follow the child's finger in 2D

Status: resolved
Type: feature

## Goal
Allow the Airplane Toy in the Airplane Sky World (`lib/controllers/airplane_sky_controller.dart`, `lib/flame/airplane_sky_game.dart`) to follow the child's finger smoothly in two dimensions (both X and Y) rather than staying pinned to `fixedAirplaneX`.

## Specification

### Flight & bounds
- **Orientation:** The Airplane Toy always faces right into the scrolling sky while gliding freely in both X and Y (no horizontal sprite flipping or 360° rotation).
- **Flight bounds:** Allow 2D movement across the full existing `safeFlightBounds` (`Rect.fromLTRB(170, 195, 1196, 860)`), which already clears the top-left Home button and top-right Parent Gate and keeps max Hotspot collision reach inside the `1366×1024` virtual viewport.
- **Entry position:** Keep `defaultAirplanePosition` at `Offset(340, 480)` on World entry.
- **Direct targeting:** Aim the Airplane Toy's center directly at the clamped touch point `(x, y)` with no offset, so touching or tapping any drifting Hotspot flies the plane straight through it.

### Motion & feel
- **Isotropic 2D follow:** Generalize the steering target from 1D altitude to a 2D `Offset`. Drive velocity with vector-length clamping (`direction * min(distance * followGain, maxFollowSpeed)`) using the existing `followGain = 7.5` and `maxFollowSpeed = 680 u/s` as starting values so diagonal, horizontal, and vertical glides move in straight lines at uniform top speed.
- **After lift & sky taps:** Lifting a drag or tapping empty sky leaves the 2D target active so the Airplane Toy finishes gliding to `(x, y)` (within `_followArrivalDistance`), then holds that 2D spot and gently bobs vertically there until the next touch.

### Input, palm tolerance & Wind-Down
- **Preserve existing pointer rules:** Keep the exact touch-down, takeover, and palm-tolerance rules in `AirplaneSkyController`:
  - Empty-sky touch-down steers immediately when nothing else is steering.
  - Touching the Airplane Toy (`isAirplaneHit`) starts as a barrel-roll candidate and only takes steering once dragged past `touchSlop` (18 pt); a quick stationary lift (`<= 600 ms`) triggers the barrel roll without drifting.
  - A resting second palm does not steal steering unless moved past `touchSlop`; a pointer that loses steering cannot reclaim until lifted.
- **Wind-Down:** Keep ignoring drags while asleep and emitting sleepy yawns/chimes + Zzzs on tap. When Wind-Down activates, the Airplane Toy sleeps and gently bobs in place at whatever 2D `(x, y)` position it currently occupies.

### Visuals & World scope
- **Nose pitch:** Keep `airplanePitchRadians` driven purely by vertical velocity (`±0.42 rad`), so climbing tilts nose up, diving tilts nose down, and pure horizontal gliding stays level.
- **Contrail wisps:** In `AirplaneToyComponent`, subtly stretch the tail contrail puffs further back when moving right and tuck them slightly tighter when moving left.
- **Propeller:** Out of scope here (belongs to the Rive `Airplane` Actor in Ticket 04).
- **Sky & Hotspots:** Keep steady leftward sky scrolling (`daytimeScrollSpeed = 135 u/s`) and right-to-left Hotspot spawning/drifting unchanged.
- **Docs & contracts:** Leave `docs/rive-contracts.md`, `GLOSSARY.md`, and `docs/adr/` unchanged.

## Likely files to update
- `lib/controllers/airplane_sky_controller.dart` (2D target/cruise/velocity state, `clampFlightPosition` clamping both X and Y to `safeFlightBounds`, expose horizontal velocity if needed for contrails, remove fixed-X pinning)
- `lib/flame/airplane_sky_game.dart` (subtle horizontal contrail stretch/tuck in `AirplaneToyComponent`)
- `test/controllers/airplane_sky_controller_test.dart` (update `fixedAirplaneX` assertions to 2D flight, clamping, cruise-in-place, and Wind-Down-in-place coverage)
- `test/ui/airplane_sky_flow_test.dart` (update `fixedAirplaneX` assertions and add 2D drag/tap assertions)
- `integration_test/ipad_walkthrough_test.dart` (update Airplane section assertions that currently check `dx == fixedAirplaneX`)

## Comments
- **2026-12-09 (grill-with-docs):** Resolved all open questions and finalized 2D flight behavior: always face right, full `safeFlightBounds`, direct-to-finger isotropic 2D follow, finish glide and bob in place after lift and on Wind-Down, vertical-only nose pitch with subtle horizontal contrail stretch/tuck, existing pointer/palm/barrel-roll rules preserved, Rive contract and domain docs unchanged. Promoted to `ready-for-agent`.
- **2026-12-09 (resolved):** Implemented 2D finger-follow in `AirplaneSkyController` and contrail stretch/tuck in `AirplaneToyComponent`, updated unit/UI/integration tests, and merged `airplane-sky-finger-follow` into `main`.
