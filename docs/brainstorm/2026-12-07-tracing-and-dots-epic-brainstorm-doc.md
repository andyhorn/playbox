---
date: 2026-12-07
topic: tracing-and-dots-epic
---

# Tracing and connect-the-dots epic: an Art Corner with wide-path tracing and tap-in-order dot pictures

## What We're Building

An **Art Corner** for Playbox. A new easel toy in the playroom fades into a corner with two choices:

- **Tracing.** The child drags a friendly traveler along a fat, forgiving path, or around a big shape: a boat across the water to an island, a bee to a flower, around a sun-circle, a heart or a star. Staying roughly on the path moves the traveler forward. Drifting off just pauses it, and lifting the finger never resets it.
- **Dots.** Connect-the-dots by tapping. The next dot glows and pulses. Tapping it draws the line from the last dot with a little sound. After the last dot, the outline fills in with the full illustration, which comes to life: the cat stretches, the boat bobs.

Both use **new everyday things** (animals, vehicles and food), not Playbox's own toys. Finishing a picture gives a short celebration, and the next one slides in from a shuffled set that doesn't repeat until every picture has been shown. There are no menus inside either mode.

## Why This Approach

**Wide paths and shapes, not letters (user choice).** `.scratch/playbox-v2-letters-numbers/map.md:42` ruled out handwriting tracing of letters and numbers as too fine-motor-heavy for age 3. Wide, forgiving paths and big shapes practise the same pre-writing strokes (lines, curves, loops) without asking for precision. Letters and numbers stay out of scope.

**Dots by tapping in order (user choice).** Tapping a glowing dot is within a 3-year-old's motor range, and the reveal is the reward. Rejected:
- **Drag dot to dot:** harder, and lines break if he lifts too early.
- **Both, by difficulty:** adds a progression system the app doesn't have.

**One easel toy leading to an Art Corner (user choice).** This is the same "corner" pattern as the Music Corner epic (`.scratch/playbox-music/spec.md`). The playroom grows by one toy. Rejected:
- **Two separate toys:** crowds the playroom's hand-placed slots and hit targets.
- **Folding into existing worlds:** changes playtested worlds.

**New everyday things (user choice) instead of reusing Playbox toys.** More variety and fresh content. The cost is new art for every picture, so the art pipeline becomes this epic's main dependency.

**Auto-advance with no menu (user choice).** There is nothing to choose and nothing to get stuck in. It matches how Shape Sorter rotates its boards.

**Patterns to reuse.**
- **Dragging:** the raw `Listener` pointer pattern with per-pointer tracking, as in the Shape Sorter (`lib/ui/shape_sorter_stage.dart:88-97`; `lib/flame/shape_sorter_game.dart:346-373`) and Fire Station (`lib/flame/fire_station_game.dart:114`). A resting palm never blocks.
- **Next-target glow:** Move & Go's prompt-pulse counter (`lib/controllers/move_and_go_controller.dart:267, 309-310`).
- **Structure:** a pure-Dart `ChangeNotifier` controller, a Flame game and a Flutter stage, like every existing destination.

## Key Decisions

Items marked *(default, not asked)* are proposals for planning to confirm. Everything else records a user answer.

- **Tracing is paths and big shapes only.** No letters or numbers.
- **Tracing feel *(default, not asked)*:**
  - The path is a wide corridor, about 120 pt across on iPad. A visual guide line runs down its centre.
  - Progress only moves forward along the path.
  - The finger can start anywhere near the traveler.
  - Going off-corridor pauses the traveler. Lifting the finger keeps progress, and the traveler waits.
  - Dots of sparkle fill the traced part.
  - Multi-touch: the first finger near the traveler drives it, and other pointers are ignored.
- **Dots:**
  - Tapping in order with the next dot glowing.
  - A wrong dot wiggles, with no buzz.
  - After the last dot, the outline fills and the picture animates.
- **Dot counts and size *(default, not asked)*:** 5–8 dots per picture, each with a generous hit radius of 64 pt or more. Dots show no numbers, since the glow guides.
- **Starter content *(default, not asked)*:**
  - Tracing: about 4 path scenes (boat → island, bee → flower, car → house, puppy → bone) and about 4 shapes (circle/sun, heart, star, square/present).
  - Dots: about 8 pictures (cat, fish, boat, apple, sun, butterfly, house, duck).
  - Every picture is new Warm Picture-Book art.
- **Flow:** finishing a picture gives a short celebration, then the next one from a non-repeating shuffle. There is no picker.
- **Shell *(default, not asked)*:**
  - The 0.8 s Home hold goes from a mode to the Art Corner, and from the corner to the playroom (same rule as the Music Corner).
  - Wind-Down finishes the current picture, then dims. Taps get the sleepy yawn and Zzz like the other destinations.
  - Quiet Mode softens sounds.
- **Corner pattern *(default, not asked)*:** whichever epic lands first, Music or Art, builds the shared "corner" destination pattern. The other reuses it.
- **Sequencing *(default, not asked)*:** a separate epic under `.scratch/playbox-art/`, after Phase 3 merges.

## Open Questions

- **Art pipeline:** every picture is new art, in the Warm Picture-Book style. That is about 16 or more illustrations plus their dot and path data. Phase 3 spec §2 names Google Gemini (`image-generator`) for art. Earlier in this session (2026-12-07), that tool was reported as unavailable, leaving only paid Figma credits. The same decision already blocks Phase 3 tickets 04 and 05, and it must be settled before this epic's art can be made. Neither the repo nor the Phase 3 docs record that decision yet.
- **Path data authoring:** how are paths and dot positions defined? Options: hand-authored point lists in Dart, or exported from the design file. A small tool may be needed to place dots on each illustration.
- **Corridor width and forgiveness:** tune on device. Should the corridor widen automatically if he keeps drifting off?
- **Spoken counting on dots:** should each dot tap say "one, two, three…"? It's a natural tie to numbers, and it depends on the warm-voice pipeline (Phase 3 ticket 06).
- **Easel toy slot:** a seventh playroom toy has to pass the 'playroom hit targets' test at 667×375 alongside the Music Toy. The playroom may need a layout rethink, or the Music and Art corners could share one "Play Corner" toy.
- **Celebration style:** the Phase 3 calm motion uses soft sunbursts and floating paper stars. Reuse those.
