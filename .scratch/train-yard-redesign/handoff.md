# Handoff: Train Yard redesign — prototype next, spec after

Next session focus: **build a throwaway logic prototype of the new Train Yard yard/switch state model, then bring its verdict back for `/to-spec`. Do not write the spec or production code yet.**

## Already recorded (do not duplicate — read these first)

- `docs/adr/0003-train-yard-switch-driven-yard.md` — the yard/switch shape decision, rejected alternatives, and consequences. Status: accepted, not yet implemented or playtested. Read it first; the full agreed decision list below restates its shape decisions so this handoff also stands alone on another machine.
- `GLOSSARY.md` — new terms: **Parade**, **Siding**, **Spur**, **Switch**, **Train Yard**, **Visit** (with `_Avoid_` terms). Use this vocabulary throughout; “level” is an avoided term for a World.
- `AGENTS.md` — Flutter (FVM, pinned in `.fvmrc`) + Flame; Home Hub / Parent Corner are Flutter widgets. Issue tracker: GitHub Issues in `andyhorn/playbox` via `gh`.

## Confirmed decisions (grilled 2026-12-24, all 23 items agreed)

1. Why: not recently playtested — decide from design evidence, not assumed child behaviour.
2. Scope: replace scene structure (not in-place tuning, not merely a second scene).
3. Core verb: new primary verb — peek-a-boo tap-the-spot boarding is not the identity to preserve.
4. Guardrails preserved: no fail states/error buzzers, zero text on child-facing surfaces, no dead taps, generous hit radii, Parade as celebration. **Exception: “always-moving” dropped** — deliberate stops/pauses allowed.
5. Art: reuse the cast (engine, cars, 5 animals, 4 hiding-spot props, backdrop) where it fits; add new props only where the new verb/structure needs them.
6. Visit shape: free play, emergent — no intended beginning/end, no route to complete.
7. Driver: child-initiated — tap the engine to set off / stop it; it pauses at stops until the child acts.
8. Track: yard with several sidings.
9. Entry: moving on arrival, auto-stops at the first stop, then child-initiated thereafter.
10. Primary verb: pull a switch.
11. Animals: wait at sidings, board on arrival — boarding is a consequence of driving, not the verb.
12. Celebration: visit every siding at least once.
13. Four sidings — tunnel, station, bush, barn reused; one waiting animal each; the fifth animal rotates in.
14. Cars always follow the engine (no shunting / dropping cars on sidings).
15. Switches: one per siding approach, tappable only while stopped.
16. Boarding is immediate on stopping at a siding.
17. A visit counts only on stopping — passing through a siding does not count.
18. Go with no switch pulled: the train continues, following the switches, until the next stop (revisiting stops is expected).
18a. Switch settings persist until changed.
18b. A go run stops at the first siding encountered along the route — switches choose the route, not the destination.
19. Celebration: victory lap — engine with all cars runs siding-to-siding through all four at parade speed with rainbow steam/bursts, then cars clear, animals refill, visited set resets, train stops at the last siding.
20. Secondary taps: cars hop, meadow/sky puff, waiting animals bounce/wave but do **not** board.
21. Switch reach: any switch, while stopped.
22. Switch definition: a spur lever / turnout — each siding is a spur off a main track; an open spur diverts the train in, a closed one lets it pass.
    - 22(a) The switch is a spur lever/turnout, not a destination selector (destination-selector and single-junction-switch models were considered and rejected).
    - 22(b) Several spurs may be open at once; the first open spur encountered wins.
    - 22(c) A spur auto-closes as the train leaves its siding, so switch+go at the current siding always continues to the next open spur — never a no-op, never a loop back.
    - 22(d) With every spur closed, the train loops the main line until the engine is tapped to stop it.
    - 22(e) Stopping on the main line (all spurs closed, engine tapped) boards no animal and counts as no visit; only stopping at a siding counts (Item 17).
23. Wind-Down: park where it is, clear cars/animals, reset the visited set, keep switch settings.

## Current code state (verified 2026-12-24; the redesign is NOT implemented)

- Single commit `cfabf9f feat: add Train Yard looping storybook train World`. No uncommitted changes to Train Yard code.
- `lib/controllers/train_yard_controller.dart` — pure-Dart `TrainYardController`: phases `chugging`/`parade`, 4 spots, 3 occupied, round target 4–5 boardings, parade 3.8s, steam puffs, Wind-Down handling. `carDistanceAt()` trails cars behind the engine by arc length.
- `lib/controllers/train_yard_tuning.dart` — closed stadium `TrainTrackLoop` (center 683,555, rx 460, ry 235) sampled by exact arc length; base speed 155, boost 1.65×, parade 1.85×; hit radii engine 92 / car 78 / spot 98; spot positions tunnel (255,290), station (1100,285), bush (255,820), barn (1110,815); 1366×1024 stage.
- `lib/flame/train_yard_game.dart` + `lib/flame/train_yard_components.dart` — Flame rendering, effects stream, `WindDownFade`. Tests: `test/controllers/train_yard_controller_test.dart`, `test/ui/train_yard_flow_test.dart`.

## Open questions the prototype must settle (do not guess in a spec)

- Main-line shape and how each spur joins it (geometry of “first open spur encountered”).
- What a switch lever looks like and reads as open/closed; whether any-switch-while-stopped is discoverable.
- Initial spur state on entry (what makes the entry run auto-stop at the first stop?).
- Victory-lap route through four sidings on a branching track.
- Engine-stop anywhere on the main line (all spurs closed): Item 22(e) decides no boarding and no visit — prototype must only confirm that feels right, not whether it is true.
- Animal rotation rule when refilling (which of the 5 animals goes to which siding, avoiding duplicates already hidden/riding — cf. current `_refillOneSpot`).

## Suggested skills for the next session

1. `/prototype` — **LOGIC branch first**: a single shareable HTML file (free-play buttons + tabbed guided walkthroughs) driving the state machine (spurs open/closed, stopped/moving, current siding, visited set, cars, animals) and surfacing full state after every action. Only add a UI branch if the logic verdict passes and switch-prop appearance needs testing.
2. `/handoff` back — record the prototype verdict (what the geometry/state model settled, what it invalidated) and point at the prototype branch (throwaway, off main).
3. `/to-spec` — synthesise into a GitHub issue (`ready-for-agent`), inlining the prototype's decision-rich state machine snippet per that skill's exception; then `/to-tickets`.
