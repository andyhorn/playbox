---
date: 2026-12-09
topic: worlds-rollout
---

# Worlds Visual and Calm Animation Rollout (Phase 3, ticket 04)

## What We're Building

Ticket 04 brings the Warm Picture-Book look and calm storybook motion to the three sandbox Worlds: Fire Station, Dig Site and Airplane Sky. Every playtested interaction stays as it is. Source: `.scratch/playbox-phase-3-polish/issues/04-worlds-visual-and-animation-rollout.md`.

The ticket ships in three stages, each with its own plan, build and merge:

- **04a: Shared foundation plus Fire Station.** It needs no new art.
  - **Already done, not re-scoped.** The Fire Truck's Rive slot with its sprite fallback (ticket 03, `fire_station_game.dart:80-91`) and the friendly popup-flames sprite (ticket 01) already ship.
  - **Gradual Wind-Down.** Each World fades into its night look over a short time instead of switching instantly. Today `backgroundColor()`, `NightSkyComponent` and each backdrop's dark colours all switch on `controller.isSleeping`, for example in `lib/flame/fire_station_game.dart:62` and `lib/flame/construction_game.dart:95`. One shared fade value replaces that toggle in all three Worlds.
  - **Fireflies and starlight.** A soft sleep atmosphere in all three Worlds, added to `lib/flame/world_stage_primitives.dart` alongside `NightSkyComponent`.
  - **Floating-star celebrations.** One shared particle that drifts gently upward, built on the existing `buildStarPath`. It replaces the bright confetti bursts in the celebration effects: Fire Station's `_spawnWaveCelebration` (`fire_station_game.dart:233`) in 04a, and Airplane Sky's `skyCelebration` in 04c. Dig Site has no celebration event today; its `ConstructionEffectType` cases are actions such as scoop, dump, stack and smash. Burst effects for taps and splashes stay.
  - **Subtle paper grain.** The ticket's Goal asks for paper grain across the Worlds. `assets/images/paper_grain.png` is already bundled, but only the Home Hub draws it (`lib/ui/home_hub_view.dart:392`, a repeating image at 0.4 opacity). 04a adds one shared grain overlay over the Flame stage of all three Worlds.
  - **Ambient sway.** A shared component for gentle cloud and tree sway.
  - **Fire Station polish.**
    - Draw the approved pilot backdrop `assets/images/fire_station_backdrop.png`. It is bundled today, but nothing draws it; `FireStationBackdrop` (`lib/flame/fire_station_backdrop.dart`) still paints rectangles and circles.
    - Give the water arc a softer painted-ribbon look.
    - Add cloud and tree sway.
  - **Ticket 03 leftovers.** Do the "Carried over from ticket 03 review" checklist in ticket 04. That includes the game mixin that tracks and disposes every slot, which 04b and 04c rely on.
  - **Art prompts.** Write one Gemini prompt for each Dig Site and Airplane Sky asset, so the user can generate art while 04a is being built.
- **04b: Dig Site.**
  - Add the user's new backdrop, and replace the five existing sprites in place, under the same file names: Excavator, Dump Truck, Crane, Dirt Mound and Block Pad.
  - Add calm dust and sparkle.
  - Add Rive slots plus an authored `.riv` for each of the three vehicles. Each `.riv` ships only if it passes the "beats the sprite" check described under Key Decisions.
- **04c: Airplane Sky.**
  - Add the user's layered sky-and-hills parallax backdrop, and replace `airplane.png` in place.
  - Replace the procedurally drawn clouds, stars and rainbow rings with soft watercolor clouds, painted stars and pastel ribbons.
  - Add the Airplane Rive slot and an authored `.riv` that includes a spinning propeller.

## Why This Approach

Three splits were considered:

- **A. Foundation first, then one World per PR (chosen).**
  - The user produces the art on their own schedule, so 04a takes all the work that needs no art and starts at once.
  - 04b and 04c reuse the shared fade, celebration and sway pieces instead of each inventing them.
  - 04a also puts the slot-disposal mixin in place before 04b adds three more slots in one World.
- **B. One World per PR, Dig Site first.** Rejected. It starts blocked on art, and the shared Wind-Down and celebration code would be built inside Dig Site, then pulled out later.
- **C. One PR for everything.** Rejected. It means one very large diff that waits on all the art, too large to review well.

## Key Decisions

- **Work happens on the branch `feat/worlds-rollout-foundation`.** It was cut from `main` at `ab7dc0e`. 04a is built on it; 04b and 04c get their own branches.
- **Claude generates the art with the Antigravity `agy` CLI, then processes and wires it.**
  - The user chose `agy` (`~/.local/bin/agy`) as the art tool on 2026-12-09, after a trial run produced the Fire Station clean plate on the first try. Gemini by hand stays the fallback.
  - The workflow:
    1. Claude writes an exact prompt for each asset: style, size, transparent background and view angle.
    2. Claude runs it with `agy -p` in an isolated scratch folder, attaching the reference image when the entry needs one, without `--dangerously-skip-permissions`. Claude checks the size and aspect, keeps the raw output, and saves the PNG in `.scratch/playbox-phase-3-polish/pilot/`.
    3. Claude processes it with `tool/process_storybook_assets.py`, which has `sprite` and `backdrop` modes and needs ImageMagick 7.
    4. Claude wires it in. A sprite that replaces an existing one keeps its file name, so `WorldAssets` (`lib/worlds/world_assets.dart`) and `test/ui/sprite_assets_test.dart` change only for new assets, such as the backdrops.
  - Every image is approved by the user before it is bundled, as in ticket 01.
  - This makes the backlog note in `.scratch/playbox-art/issues/02-picture-content-pipeline.md:4` out of date. That note says Gemini is unavailable and that this blocks tickets 04 and 05.
- **Each of the four new vehicles gets an authored `.riv`: Excavator, Dump Truck, Crane and Airplane.**
  - **This overrides the recommendation.** The recommendation was slots only, with no new `.riv`: the sprite shows, and a file can be added later without a code change.
  - The user chose to author all four files with OpenRive, as for the Fire Truck proof.
  - **Accepted risk:** about four OpenRive builds, each checked on the iPad. Also, hand-built vector art may clash with the new gouache sprites.
  - **Gate:** the ticket says to ship a `.riv` "only where it beats the sprite". In 04b and 04c, each file ships only after a side-by-side check against its gouache sprite on the iPad, and the user picks the winner.
    - If the file loses, it is not bundled, and the slot keeps showing the sprite.
    - Either way, the slot and contract are wired.
- **Amended 2026-12-10 (user decision):** the three Dig Site `.riv` files are deferred to the Dig Site redesign (`.scratch/playbox-backlog/issues/04-dig-site-redesign.md`), because it changes the vehicle actions they bind to. 04b still wires the slots, which show the sprites. This settles the "Backlog redesigns versus the `.riv` work" question below for the Dig Site. The Airplane decision is unchanged.
- **Amended 2026-12-10 (user decision):** there is no `airplane.riv` either. The current painting stays, its propeller is cut into its own layer and spun in Flame, and the slot is wired and shows the sprite. The Airplane contract therefore gains no propeller property, which the list below still says it does.
- **Each `.riv` follows the existing contract.** Names, sizes and properties come from `docs/rive-contracts.md`, following the contract rules recorded there, some of which come from OpenRive limits:
  - the view model is named `<Artboard> Data`;
  - there are no enum properties;
  - the artboard fill is transparent;
  - artboard clipping is off;
  - The Airplane contract gains a propeller property in 04c.
- **Dig Site vehicles get one slot each, inside `ConstructionVehicleComponent`** (`lib/flame/construction_game.dart:438`), as `docs/rive-contracts.md` already states. The component draws all three vehicles today:
  - it switches on the active vehicle;
  - it flips the canvas for `facingLeft`;
  - it draws the dump truck's rocks and tilt and the crane's hook block itself.
  - So 04b must move per-vehicle drawing into each vehicle's fallback layer and show only the active slot. That makes 04b the heaviest stage.
- **The Wind-Down fade is a presentation concern.** Controllers keep the boolean `isSleeping`. The Flame side eases a 0-1 fade value toward it, and every night element reads that value. No controller or gameplay change is needed. The plan settles the fade length; the starting proposal is about 2-3 seconds.
- **The Wind-Down look on sprites does not change.** Sprites keep the `#7B8CA8` modulate in `WorldAssets.spritePaint(sleeping:)` (`lib/worlds/world_assets.dart:104`), because the Rive contract tells `.riv` authors to match it. The fade can blend toward that modulate, but it ends at the same colour.

## Open Questions

- **Fade length and curve.** The plan proposes values, and they are checked on the iPad. Does the fade run in both directions, into and out of Wind-Down, or only into it?
- **Fire Station backdrop and the procedural layers.** The pilot PNG already paints the firehouse, and probably sky and ground too; this is unconfirmed, and the plan must look at the PNG. That decides whether the `skyColor` background and the ground `RectangleComponent` stay. Night mode then needs either a dimmed PNG or a separate night overlay.
- **Tests that name the backdrop classes.** `FireStationBackdrop`, `DigSiteBackdrop` and `AirplaneSkyBackdrop` are named in `test/ui/world_stage_view_test.dart`, `test/ui/fire_station_flow_test.dart`, `test/ui/dig_site_flow_test.dart`, `test/ui/airplane_sky_flow_test.dart` and `test/ui/playbox_app_test.dart`. The plan decides whether to keep the class names or update those tests.
- **Splitting the ticket file.** Should `.scratch/playbox-phase-3-polish/issues/04-worlds-visual-and-animation-rollout.md` become three files, 04a, 04b and 04c, or stay as one file with stage sections? The proposal is three files, so ticket 07's "blocked by 04" can point at 04c.
- **Backlog redesigns versus the `.riv` work.** Two untriaged backlog tickets overlap this one:
  - `.scratch/playbox-backlog/issues/04-dig-site-redesign.md` adds new vehicle actions: the excavator swings and dumps into the truck, the truck drives to another pile, and the crane gains actions. Those would change the Dig Site contracts that the 04b `.riv` files bind to.
  - `.scratch/playbox-backlog/issues/03-fire-station-redesign.md` adds a bigger multi-building scene and drag-to-spray, which could replace the 04a backdrop.
  - **For the user to decide before 04b is planned:** author the three Dig Site `.riv` files before that redesign is triaged, or wire the slots and defer the files? Deferring would reopen the decision to author a `.riv` for each vehicle. 04a's backdrop wiring is cheap enough to redo.
- **Prompt hand-off.** Where does the prompt file live: the ticket folder or `docs/`? The plan picks one, with a file name for each asset matching what `WorldAssets` expects.
