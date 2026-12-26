# Prototype verdict: Train Yard switch-yard logic

Prototype: `prototype/train-yard-switch-logic` branch, commit `1ec7f70` —
`.scratch/train-yard-redesign/prototype.html` (single throwaway HTML file,
free play + 9 guided walkthroughs). Logic branch only; switch-lever art and
production code were deliberately not touched. Verdict recorded after the
author reviewed the prototype and confirmed the logic is sound.

## Settled by the prototype

- **H1 — Geometry.** Keep the existing closed stadium main line
  (`TrainTrackLoop`, centre 683,555, rx 460, ry 235). Junctions in clockwise
  travel order: **tunnel → station → barn → bush**. Each spur branches
  outward from its junction to the existing prop position (top spurs north,
  bottom spurs south). "First open spur encountered" = first junction in
  that cyclic order from the departure point.
- **H2 — Entry.** Train starts on the main line just before the tunnel
  junction, moving. Initial spur state: **first-only** (tunnel open, others
  closed) → auto-stops at tunnel. All-open also stops at tunnel (first-open
  wins) but was rejected: it hides the one-open affordance the child can
  see. All-closed was shown to loop forever — it cannot satisfy Item 9.
- **H3 — GO runs are atomic to the next siding.** Engine-tap stop-anywhere
  applies only to an all-closed main-line loop. A go run to a siding has no
  mid-run stop (no position to stop *at* in the discrete model).
- **H4 — Main-line stop convention.** Stopping during a loop lands just
  **before the next junction ahead** (first junction not yet passed); the
  next GO scans from that junction inclusively. No boarding, no visit.
- **H5 — Auto-close on departure only.** The current siding's spur closes at
  the moment of GO, before scanning — even if the child just pulled it open.
  Arrival does not close a spur; settings persist until pulled again.
- **H6 — Parade lap = circuit.** From the 4th-visited siding, forced diverts
  in cyclic order for **4 legs, returning to the starting siding** (each
  siding stopped once, final stop = start). No boarding, no visit tracking
  during the lap. Then cars clear, animals refill, visited resets, spurs
  left as auto-closed by departures. The 3-leg "remaining" variant (ends at
  the predecessor) was rejected: shorter, and the final stop is not the
  siding that triggered the parade.
- **H7 — Animals.** Every siding refills immediately on boarding (one waiting
  animal each, always). Refill prefers an animal neither waiting nor riding,
  then one not waiting (duplicate rider only when all 5 are accounted for) —
  the current `_refillOneSpot` pool logic, applied per-siding instead of a
  random spot. Initial fill is 4 distinct animals; the 5th rotates in on the
  first refill. A stop at a siding with no waiting animal (only possible
  after Wind-Down) boards nobody but still counts as a visit.

## Invalidated by the prototype

- All-closed initial spurs (entry never auto-stops).
- Mid-run engine stop on a go-to-siding run (no defined stop position).
- Closing a spur on arrival (breaks persistence; only departure auto-closes).
- Picking a random spot to refill on boarding (replaced by per-siding refill).
- Capping cars at 4 (cars accumulate per boarding; a revisit before the
  parade completes can give 5+ cars, and the duplicate-rider fallback can
  then occur — accepted, see H7).
- "Victory lap through four sidings" as an unspecified route (settled: H6).

## Not settled (deliberately — next implementation work, not logic)

- Switch lever appearance and how open/closed reads at a glance (logic
  prototype only). Production needs a new lever prop; hit radii must stay
  generous (reuse the existing 92/78/98 spirit, switch radius at least spot
  scale). Acceptance is legibility without text, not a specific drawing.
- Production track math: a graph (main loop + spur paths) with arc-length
  sampling for engine and trailing cars. The prototype schematic is not
  track math.
- Parade timing/speed feel (production reuses parade speed 1.85×, rainbow
  steam/bursts from the current controller).

## Verification

Core state machine extracted from the HTML and asserted headlessly in Node
(entry variants, first-open-wins, persistence, pass-through, all-closed
loop, both lap variants, Wind-Down spur retention, secondary taps,
determinism) — all passed; caught and fixed a `stepParade` wiring bug.
Full script syntax-checked; headless Chrome render clean. Existing
`train_yard_controller_test.dart` still 10/10 (unchanged code).
