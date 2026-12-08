---
date: 2026-12-07
topic: toddler-direction-controls
---

# Toddler-friendly direction controls for Airplane Sky and Move & Go

## What We're Building

The 3-year-old's first playtest of the Phase 3 build (reported 2026-12-07) found the directional buttons in both games confusing. In **Airplane Sky**, the Up and Down hold buttons go away. The child puts a finger anywhere in the sky and the plane glides to that finger's height, tilting its nose as it climbs or dives. A quick tap on the plane, without moving the finger, still does the barrel roll.

In **Move & Go**, the split arrow clusters go away (today Left and Right sit bottom-left, Up and Down bottom-right). All four arrows move to their true positions around the runner: Jump Up above him, Duck Down below him, and Go Left and Go Right beside him. The prompted arrow pulses. The other three are dimmed but can still be tapped.

## Why This Approach

**Airplane Sky.** Three options were considered:
- **Drag anywhere (chosen).** It is the most forgiving: a toddler who misses the plane still flies it, and following the finger's height maps directly to "make it go up or down".

  This is not the plane's first finger control. Phase 2 shipped follow-finger flight (commit `0777fd3`; `.scratch/playbox-phase-2/issues/02-airplane-sky-world.md`), and the same day `495fd1f` replaced it with a fixed x and Up/Down hold buttons. The user confirmed why: the plane chased the finger in 2D, wandering sideways and feeling chaotic. Height-only drag keeps x pinned at 340, which removes that failure. The Phase 2 implementation is in git history and may be reusable, including its palm tolerance.
- **Grab the plane.** Rejected: the child must first hit a moving target.
- **Tap to fly there.** Rejected: it loses the feel of flying the plane.

Drag-anywhere reuses the app's raw-`Listener` pointer pattern (down, move, up, cancel), the same one the Shape Sorter uses (`lib/ui/shape_sorter_stage.dart:88-97`; handlers in `lib/flame/shape_sorter_game.dart:346-373`). It feeds the same vertical-velocity path that drives nose pitch today. `_updateAirplaneMotion` is at `lib/controllers/airplane_sky_controller.dart:566`, and it computes pitch from `_verticalVelocity / verticalFlightSpeed` at lines 591-594.

**Move & Go.** Three options were considered:
- **Only the needed arrow, beside the runner.** The least confusing. Not chosen: it removes choice, and the wrong-press wiggle would never fire.
- **One central 4-arrow pad.** It keeps choice, but the positions are abstract.
- **All four arrows around the runner (chosen).** Each arrow's position *is* its meaning, the pulse and the spoken prompt point to the right one, and both choice and the gentle wiggle are kept.

Arrows already reach the game through one entry point, `MoveAndGoController.pressDirection(MoveDirection)` (controller line 355). That makes this a UI-layer change: the prompt loop is untouched.

## Key Decisions

- **The spec is amended.** The playtest supersedes three passages:
  - `.scratch/playbox-phase-3-polish/spec.md:18-21`, "preserve ... exact", which lists the "raw-pointer Up/Down altitude hold buttons";
  - `spec.md:56`, where Tactile UI Chrome lists the Airplane Up and Down hold buttons and the Move & Go 4-way arrow buttons;
  - `.scratch/playbox-phase-3-polish/issues/02-playroom-home-hub-app-icon-and-shell-polish.md:12`, the chrome restyle scope.

  They become "drag anywhere in the sky to set altitude" and "four arrows around the runner".
- **What stays the same:**
  - Airplane Sky: the fixed plane x of 340, `safeFlightBounds`, drifting clouds, stars and rings, the 5-collectible celebration, and Wind-Down.
  - Move & Go: the 5.2 s obstacle approach, the gentle wiggle on a wrong press with no penalty (`_handleNonMatchingPress`, controller lines 629-646), stumble and head-rub on a miss, the 5-prompt celebration, Forest and City cycling, the idle re-prompt, and Wind-Down.
- **The plane follows the finger's height, not the finger's movement.** The finger's world y, clamped to `safeFlightBounds`, becomes the target altitude. The plane eases toward that target through the velocity path, so a fast swipe still produces a smooth glide with nose pitch.
- **The barrel roll moves to tap-up.** Today it fires on pointer-down on the plane (`handlePointerDown` at controller lines 307-316). It will fire only on a tap: pointer-up within a small slop distance and time of the pointer-down, on the plane. A drag that starts on the plane flies it instead.
- **On release, the plane holds the altitude where it was let go.** This uses the existing cruise-altitude-and-bob behavior.
- **Which finger steers:**
  - The first pointer in the sky steers from the moment it touches down, so a finger that is placed and held still still sets the height.
  - A later pointer takes over only once it moves.
  - A pointer that lands while another is steering, and never moves, never steers. A resting palm therefore can't freeze the plane or fight it, which keeps the app's "resting palm never blocks" guarantee.
- **Wind-Down:** drags are ignored while the plane is asleep. Taps keep today's Zzz and yawn behavior.
- **Move & Go arrows:**
  - They are anchored around the runner's screen position, mapped from virtual (683, 640) to widget coordinates.
  - Unchanged: the accessibility labels ('Go Left', 'Go Right', 'Jump Up', 'Duck Down'), the per-direction icon colors, multi-pointer presses, and hiding during Wind-Down.
- **Tests:**
  - **Rewrite** the Airplane Sky suites that drive flight with Fly Up and Fly Down or `setHoldingUp`/`setHoldingDown`: `test/ui/airplane_sky_flow_test.dart`, `test/controllers/airplane_sky_controller_test.dart`, and the Fly Up/Down section of `integration_test/ipad_walkthrough_test.dart`, around lines 228-232. The behavior they cover moves to drag equivalents: climb, clamp, pitch, fixed x, palm rest, Wind-Down, and compact layout. The barrel roll moves to tap-up, so `airplane_sky_controller_test.dart:515-517` (a roll on pointer-down alone) changes too.
  - **Keep** the Move & Go layout tests (`test/ui/move_and_go_flow_test.dart:148-166, 199-220`). They check only minimum size, no overlap with Home, the Gate or each other, and staying on screen. The around-runner layout should still pass them. The walkthrough's Move & Go section (lines 317-361) taps by label and also stays.
  - **Add** Move & Go assertions placing each arrow relative to the runner (Up above, Down below, Left and Right beside), at the iPad size and at 667×375.
- **Base:** this builds on the enlarged Home and Parent Gate buttons, which are still uncommitted in the working tree. Commit those first.

## Open Questions

- **Testing and accessibility without Fly Up and Fly Down.** Removing them also removes the plane's only labeled controls. How will widget and integration tests drive flight: a gesture on the stage `Listener`, or a semantics action on the sky? Does VoiceOver need an equivalent, such as a labeled sky region with increase and decrease actions?
- **Up arrow vs the obstacle and the jump.** An arrow above the runner may cover obstacles coming from the horizon. It may also clash with his jump: the jumpUp pose rises up to −158 × reactWeight at scale 1.12 (`lib/flame/move_and_go_game.dart:2012-2017`), and the up-wiggle offset is −32 (`:2026`). Measure the obstacle path and the jump arc in planning, pick offsets, then confirm on device.
- **Arrows vs runner taps.** A tap on the runner (`tapRunner`, controller line 377; `runnerHitRadius` 130 at :211) must still reach him, so arrows placed around him must not swallow it.
- **Arrow size and crowding.** Today's 124 pt arrows (76 pt compact) around a 220×260 runner may crowd the scene, especially at 667×375. They must still clear the enlarged Home and Gate buttons.
- **Flutter overlay or Flame component for the arrows.** The leaning is a Flutter overlay with a new virtual-to-widget mapping, which keeps `DirectionalArrowButton`, its semantics and its tests. A Flame component would track the runner more naturally.
- **Barrel-roll tap thresholds.** About 18 pt of slop and about 300 ms? Tune on device.
- **How fast the plane follows the finger.** The current 440 u/s climb speed may feel laggy under a finger, and dragging may need a faster follow rate. Tune on device.
