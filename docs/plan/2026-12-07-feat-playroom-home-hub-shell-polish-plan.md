---
title: "feat: playroom home hub and storybook shell polish"
type: feat
date: 2026-12-07
---

## feat: Playroom Home Hub and storybook shell polish (Phase 3, ticket 02) - Standard

## Overview

This plan covers ticket 02 of Playbox Phase 3 (`.scratch/playbox-phase-3-polish/issues/02-playroom-home-hub-app-icon-and-shell-polish.md`, spec `.scratch/playbox-phase-3-polish/spec.md`). It does three things:

- Replaces the 3+2 picture-card Home Hub with the approved Sunlit Playroom, with toys resting on a wooden shelf and a woven rug.
- Adds a warm-cream fade between the Home Hub and every destination.
- Restyles the child-facing hold buttons, arrow buttons and Parent Corner in painted-wood, cream and parchment.

The approved Stage 1 art, App Icon set, LaunchImage set and cream launch background are committed in `b197d32`. This ticket only fixes the stale launch-image resource size and verifies those assets.

## Problem Statement / Motivation

The user approved the Stage 1 playroom mock, after one correction: the shelf toys must rest *on* the shelf. The shipped Home Hub still shows the v1 gradient cards, and the shell chrome still uses the cool Material greys and blues that the family feedback asked to replace.

Adding a fade transition would also expose flow gaps the instant swap currently hides. `PlayboxController.enterWorld` (`lib/controllers/playbox_controller.dart:26`) has no re-entry guard, and the outgoing screen would stay tappable during a fade.

## Proposed Solution

### Decisions already made

| Topic | Decision | Source |
|---|---|---|
| Toy tap sound | No new chime. The existing world entry sound stays the only cue; ticket 06 adds the warm chime. | User, 2026-12-07 |
| Home Hub in Wind-Down | Idle sway stops, a soft dusk tint covers the whole screen, and toys stay tappable. The existing `windDownChime` routing is unchanged. | User, 2026-12-07 |
| Ambient Soundscapes toggle | Moved to ticket 06, so the setting ships together with the audio it controls. Ticket 02 only restyles Parent Corner. | User, 2026-12-07 |
| Stage scaling | A fixed 1366×1024 stage, scaled with `BoxFit.contain`, full-bleed (no `SafeArea`). Side or top bars continue the wall, baseboard and floor colors (see §2). | Approved mock box model; stress test |
| Parent Gate | Stays at `top: 16, right: 16`, 56 px, under `SafeArea`. Only its colors change. | Spec constraint (playtested safety) |
| Transition | A fade through cream: the outgoing screen fades out over the first half, the incoming screen fades in over the second. Total `kStorybookFadeDuration = Duration(milliseconds: 480)`. | Ticket 02 |
| Reduce Motion | Reduce Motion is on when `PlatformDispatcher.accessibilityFeatures.reduceMotion` or `.disableAnimations` is set. iOS Reduce Motion sets only `reduceMotion` (Flutter 3.47.8 `media_query.dart:666-669`). When on: the swap is instant, there is no idle sway, and the press-lift jumps without animation. | Stress test (adversary) |

### 1. Storybook palette tokens (`lib/ui/storybook_palette.dart`, new)

`abstract final class StorybookPalette` holds:

- The 10 approved colors: `paperCream 0xFFFAF4E6`, `warmParchment 0xFFF2E6CE`, `birchWood 0xFFD8B07E`, `deepWalnut 0xFF5A4032`, `terracottaRed 0xFFD9533F`, `marigoldOchre 0xFFE9B44C`, `sageMeadow 0xFF7BA674`, `skyWatercolor 0xFF9BC8DE`, `softSlate 0xFF6C8294`, `duskIndigo 0xFF2B3553`.
- `birchLedge 0xFFC49A6C`.
- Four playroom edge colors sampled from `playroom_backdrop.png`'s edge columns: `playroomWall 0xFFFAF0DB`, `playroomBaseboard 0xFFDEAA79`, `playroomFloorLeft 0xFFD69A5C`, `playroomFloorRight 0xFFDDA766`. The floor is sampled per side because the right edge runs lighter.

Every restyle below uses these tokens instead of literal colors.

### 2. Playroom Home Hub (`lib/ui/home_hub_view.dart`, rewrite)

The public API is `HomeHubView({required worlds, required onSelectWorld, bool windDownActive = false, bool reduceMotion = false})`. The existing two parameters are unchanged.

**Stage.** A `LayoutBuilder` computes `scale = min(W/1366, H/1024)` and a centered `stageRect`. Every element is positioned in stage coordinates × `scale`.

**Layer order** (bottom to top):

1. **Bars.** Full screen.
   - Side bars use a vertical `LinearGradient` aligned to `stageRect`: `playroomWall` from 0 to 67.0%, `playroomBaseboard` from 67.0% to 70.5%, then `playroomFloorLeft` (left bar) or `playroomFloorRight` (right bar). These are hard stops.
   - Any area above or below the stage is `playroomWall` or `playroomFloorLeft`.
2. **Backdrop.** `assets/images/playroom_backdrop.png` with `BoxFit.fill`, exactly filling `stageRect`.
3. **Contact shadows.** These ignore pointers.
4. **Toys.**
5. **Paper grain.** Full screen.
6. **Wind-Down dusk tint.** Full screen.

Layers 1–3 go in one static `RepaintBoundary`. Each toy has its own `RepaintBoundary`, and layers 5 and 6 sit in a separate `IgnorePointer` + `RepaintBoundary`.

**Placement table.** This is a `static const Map<WorldId, _ToySlot>`, keyed by `WorldId` and not by list order. A world missing from the map is not drawn; a debug `assert` flags it. The values are stage percentages, copied verbatim from the approved mock (`.scratch/playbox-phase-3-polish/pilot/home-shelf-fix-mock.html`, committed). Each toy's art height comes from its PNG's own aspect ratio. Do not trim the PNGs.

| WorldId | Asset (`WorldAssets.homeCardImageAsset`) | Pixel size (checked 2026-12-07) | left | bottom | width |
|---|---|---|---|---|---|
| airplaneSky | `home_airplane_sky.png` | 640×325 | 32.1% | 47.5% | 20.1% |
| shapeSorter | `home_shape_sorter.png` | 519×479 | 55.0% | 47.6% | 15.4% |
| moveAndGo | `home_move_and_go.png` | 320×560 | 78.2% | 47.6% | 9.7% |
| fireStation | `home_fire_station.png` | 640×450 | 21.2% | 10.2% | 25.3% |
| digSite | `home_dig_site.png` | 640×481 | 53.8% | 10.4% | 24.5% |

**Contact shadows.** A radial ellipse, `Color(0x475A4032)` fading to transparent at the 72% stop. Each is given as left / top / width / height %:

| Toy | left | top | width | height |
|---|---|---|---|---|
| airplane | 33.5 | 50.2 | 17.2 | 2.8 |
| shape sorter | 55.0 | 50.2 | 14.8 | 2.8 |
| move & go | 77.8 | 50.2 | 10.6 | 2.8 |
| fire station | 21.8 | 87.0 | 23.8 | 3.4 |
| dig site | 54.2 | 87.0 | 23.0 | 3.4 |

**Paper grain.** `assets/images/paper_grain.png` drawn with a `DecorationImage` using `ImageRepeat.repeat`, at opacity 0.4. Use a `DecoratedBox`.

**Backdrop.** Drawn with a `DecorationImage` (`BoxFit.fill`) in a `DecoratedBox`, like the grain.

**Wind-Down tint.** `duskIndigo` at alpha 0.28, faded with `AnimatedOpacity` over 1200 ms (finite, or 0 ms when `reduceMotion`).

**Toy widget (`_PlayroomToy`, a StatefulWidget).**

- **Hit target.** An explicit `Positioned` box equal to the art rect, inflated on each side by `max(12 × scale, (minTarget − side) / 2)`. `minTarget` is 64 when `scale ≥ 0.7`, otherwise 44. The adversary's arithmetic shows this gives no overlap at all four test viewports.
  - The structure is `Semantics(button: true, label: world.accessibilityLabel)` → `GestureDetector(behavior: HitTestBehavior.opaque)` → the inflated box.
  - Inside that box, the art is positioned at its exact rect, inside the sway and lift transforms. The `GestureDetector` is outside the transforms, so the hit region does not sway.
- **Input.**
  - `onTapDown` lifts the toy.
  - `onTapUp` drops it, then calls `onSelectWorld(id)`.
  - `onTapCancel` drops it.
  - Entry fires on tap-up, matching today's `InkWell`. A drag off the toy cancels.
- **Press-lift.** −6 × scale px and scale 1.04, animated over 140 ms (0 ms when `reduceMotion`), pivoting at `Alignment.bottomCenter`.
- **Idle sway.** `_HomeHubViewState` owns a single repeating `AnimationController` (4 s period). Each toy applies a ±1.2° rotation with its own phase offset, pivoting at `Alignment.bottomCenter`. No `Timer`s. The controller is *stopped* (not just ignored) when `reduceMotion || windDownActive`, and restarted in `didUpdateWidget` when both become false. When sway is off, each toy's angle is exactly `0` (gate it with `swayEnabled ? amplitude * sin(2π·(t + phase)) : 0`). A stopped controller with a phase offset would otherwise freeze toys mid-tilt.

### 3. Shell: fade, Reduce Motion, precache (`lib/ui/playbox_app.dart`)

- **Reduce Motion.** `_PlayboxAppState` mixes in `WidgetsBindingObserver`. It reads `WidgetsBinding.instance.platformDispatcher.accessibilityFeatures`, computing `_reduceMotion = f.reduceMotion || f.disableAnimations`, in `initState`. It updates the value with `setState` in `didChangeAccessibilityFeatures`. Register with `WidgetsBinding.instance.addObserver(this)` in `initState` and unregister with `removeObserver(this)` in `dispose`; without them the callback never fires.
  - Do **not** call `MediaQuery.*Of(context)` in `_PlayboxAppState.build`: that context is above `MaterialApp` and has no `MediaQuery`.
- **Screen key.** Keep `int _screenSerial` and the last-seen `WorldId?`. When `_controller.activeWorld` changes, increment the serial. The switcher child key is `ValueKey<int>(_screenSerial)`. Keys are unique per transition, so re-entering the same world while its old instance is still fading out can never produce duplicate keys. Parent Corner `setState`s never change the key. Increment the serial in a `_controller.addListener` callback registered in `initState` (removed in `dispose`) that compares `activeWorld?.id` with the last-seen id and calls `setState`. Never mutate state inside the `ListenableBuilder` builder.
- **Switcher.** Inside the existing `Positioned.fill`, below the Parent Gate and Parent Corner siblings, place a `ColoredBox(StorybookPalette.paperCream)` containing an `AnimatedSwitcher`:
  - `duration: _reduceMotion ? Duration.zero : kStorybookFadeDuration`;
  - `switchInCurve: Interval(0.5, 1.0, curve: Curves.easeOut)`;
  - `switchOutCurve: Interval(0.5, 1.0, curve: Curves.easeIn)`;
  - `layoutBuilder: (current, previous) => Stack(fit: StackFit.expand, children: [...previous, ?current])`.
- **Fade wrapper.** The `transitionBuilder` returns `_StorybookFadeTransition(animation: animation, child: child)`, which **extends `AnimatedWidget`** so it rebuilds as the animation's status changes.
  - `isOutgoing = status == reverse || status == dismissed`.
  - `interactive = !isOutgoing && animation.value >= 0.5`. This is roughly when the incoming screen is visibly present, and it shortens the dead-tap window to about 300 ms.
  - The child is wrapped in `FadeTransition(opacity: animation)`, `IgnorePointer(ignoring: !interactive)` and `ExcludeSemantics(excluding: isOutgoing)`.
- **Constant.** `kStorybookFadeDuration` is a public top-level const in `lib/ui/storybook_fade.dart`. The fade wrapper lives in the same file.
- **Wiring.** The outer builder keeps listening to `_controller` only. Inside the Home branch, wrap `HomeHubView` in its own `ListenableBuilder(listenable: _parentSettings)`, passing `windDownActive: _parentSettings.windDownActive` and `reduceMotion: _reduceMotion`. This way the per-second Wind-Down countdown `tick()` never rebuilds an active stage.
- **Precache.** In `_PlayboxAppState.didChangeDependencies`, on the first call only (guard with a bool), call `precacheImage(AssetImage(...), context)` for the backdrop, the five home toys and the grain. This works above `MaterialApp` because `createLocalImageConfiguration` uses `maybeOf` lookups.
- **Known behavior.** Flame's `GameLoop` uses a raw `Ticker` and ignores `TickerMode` (verified in flame 1.38.2 `game_loop.dart:18`). An outgoing stage keeps ticking until its fade-out completes (≤ 480 ms). This is accepted: there is no input or semantics, and it is torn down as today.

### 4. Controller re-entry guard (`lib/controllers/playbox_controller.dart`)

`enterWorld` returns immediately, with no sound and no notify, when `_activeWorld != null`.

### 5. Storybook chrome (visual only)

These stay unchanged:

- hit-area size and position;
- `Semantics` labels;
- hold durations;
- raw-pointer logic;
- pulse timings;
- the `CircularProgressIndicator` inside `HoldRingButton` (`test/ui/playbox_app_test.dart:207` reads its `.value`).

The restyles:

- **`HoldRingButton` (`lib/ui/hold_ring_button.dart`)** defaults:
  - face: `paperCream` at alpha 0.92;
  - border: 2.5 px `deepWalnut`;
  - ledge shadow: `birchLedge`, offset (0, 3), blur 0;
  - icon: `deepWalnut`;
  - ring: `terracottaRed`;
  - ring track: `deepWalnut` at alpha 0.10.

  Add `borderColor` and `ledgeColor` parameters (nullable means none). The ledge replaces the existing black blur drop shadow; `showShadow` keeps its meaning (draw the ledge or not). `ParentGateButton` keeps `showShadow: false`.
- **`ParentGateButton`:** 56 px with a 26 px icon, kept deliberately quiet.
  - face: `paperCream` at alpha 0.55;
  - border: `deepWalnut` at alpha 0.35;
  - icon: `deepWalnut` at alpha 0.7;
  - ring: `softSlate`;
  - no ledge.
- **`HomeHoldButton`:** inherits the defaults.
- **`AltitudeHoldButton` (`lib/ui/airplane_sky_stage.dart:147`) and `DirectionalArrowButton` (`lib/ui/move_and_go_stage.dart:192`):** `paperCream` face, a 2.5 px `deepWalnut` edge, and a `birchLedge` ledge. Direction cues are kept by moving each button's accent color onto its **icon**:
  - Move & Go keeps using `moveDirectionAccentColor(direction)` (`lib/flame/move_and_go_game.dart:21-26`), so the in-world prompt badge still matches its button.
  - Airplane Sky passes `color: StorybookPalette.paperCream`, with icon accents `0xFFFB8C00` for up and `0xFF00897B` for down (today's pressed colors, `airplane_sky_stage.dart:119-129`).
  - Add an `iconColor` parameter to `AltitudeHoldButton`; its icon is hard-coded `Colors.white` today (`airplane_sky_stage.dart:242`).
  - Pressed face: `birchWood`.
  - Prompt and active glow: `marigoldOchre`.

### 6. Parent Corner restyle (`lib/ui/parent_corner_overlay.dart`)

- Scrim: `deepWalnut` at alpha 0.45.
- Card: `warmParchment` with a 2 px `deepWalnut` border at alpha 0.5, radius 28 and a `birchLedge` ledge.
- Text and icons: `deepWalnut` and `softSlate`.
- Slider, switch and button accents: `terracottaRed`, via a local `Theme` (`ColorScheme.fromSeed(seedColor: terracottaRed)`, or explicit component themes).
- Keep: `SingleChildScrollView`, the `'Close Parent Corner'` tooltip, every label string, and the section order.
- Add `key: const ValueKey('quietModeSwitch')` to the Quiet Mode `SwitchListTile`, so ticket 06 can add a second switch without breaking finders.

### 7. Launch screen (`ios/Runner/Base.lproj/LaunchScreen.storyboard:35`)

Change `<image name="LaunchImage" width="168" height="185"/>` to `width="180" height="180"`. Nothing else changes.

### 8. Tests

**Shared helper (`test/helpers/storybook_fade.dart`, new).** `Future<void> pumpStorybookFade(WidgetTester tester)` pumps `kStorybookFadeDuration + const Duration(milliseconds: 16)`. Use it after **every** Home↔world transition in widget tests. The fade runs on the vsync ticker; hold progress runs on the injected `Clock`. Pump each separately.

**Every existing file that transitions through `PlayboxApp`.** Insert `pumpStorybookFade` after each toy tap and after each Home-hold return. The re-search grep below is the authoritative list; the line numbers here are the known starting points (checked 2026-12-07):

- `test/ui/fire_station_flow_test.dart:75-78` and `:201`
- `test/ui/dig_site_flow_test.dart:62-65`
- `test/ui/airplane_sky_flow_test.dart:77-80` and `:420-423`
- `test/ui/move_and_go_flow_test.dart:72-75`
- `test/ui/shape_sorter_flow_test.dart:76-79`
- The return-home assertions in each flow test (for example `airplane_sky_flow_test.dart:559-560`). Pump the fade after the Home hold, before asserting Home Hub labels or `findsNothing` on the stage.
- `test/ui/sprite_assets_test.dart:110-113` and the later enters. At `:77-92`, filter `find.byType(Image)` by home-toy asset names and compare them as a set (`unorderedEquals`), since slot order is no longer list order.
- `test/ui/playbox_app_test.dart`:
  - Replace `expectBalancedFiveTileHomeHub` (`:75`) with `expectPlayroomHomeHub`, which uses the hit-target invariants below.
  - Pump the fade before every `findsNothing` or `findsOneWidget` check after a transition: `:160-173`, `:188-228`, `:244-268`, the loop at `:307-328`, the `:416→418` transition, and the later entries at `:444`, `:513`, `:543`, `:596`, `:683` and `:724`.
  - Pump the fade after the toy tap at `:405`, before the Home hold at `:411`.
  - Replace `find.byType(Switch)` (`:398`) with `find.byKey(const ValueKey('quietModeSwitch'))`. Do the same for `find.byType(Switch)` at `fire_station_flow_test.dart:196`, `airplane_sky_flow_test.dart:415` and `shape_sorter_flow_test.dart:378`.
- `integration_test/ipad_walkthrough_test.dart`:
  - Replace the Home Hub `pumpAndSettle` calls (`:64`, `:86`); idle sway repeats forever, so they would time out.
  - At every destination entry (`:93-96`, `:142-145`, `:204-207`, `:254-257`, `:300-303`), replace the `pump(250ms)` with a pump of at least `kStorybookFadeDuration + 16ms` before tapping inside the world.

**Re-search before finishing.** Run `grep -rn "bySemanticsLabel('\(Fire Station\|Dig Site\|Airplane Sky\|Shape Sorter\|Move & Go\)')" test integration_test` and give every hit the same treatment.

**New and updated tests.** Names must be exactly as quoted; the success criteria select them by name.

- **`test/controllers/playbox_controller_test.dart`**
  - `'enterWorld is ignored while a world is active'`: one cue, `activeWorld` unchanged.
- **`test/ui/home_hub_view_test.dart`** (new; pumps `HomeHubView` directly in a `MaterialApp`)
  - `'places toys on shelf and rug'`: at 1366×1024 with `reduceMotion: true` (no sway), each toy's art rect matches the table within 1 px on left, bottom and width. Assert against the table, not toy against toy.
  - `'playroom hit targets'`: at 667×375, 1024×768, 1180×820 and 1366×1024, with `reduceMotion: true`:
    - every hit rect is inside the screen;
    - no two hit rects overlap;
    - no hit rect overlaps the gate rect `Rect.fromLTWH(W-72, 16, 56, 56)`;
    - min side ≥ 64 at the three iPad sizes and ≥ 44 at 667×375;
    - all five labels are found;
    - `find.byType(Text)` finds nothing;
    - a `tapAt` 2 px inside the inflated edge, outside the art rect, fires `onSelectWorld`.
  - `'asset aspect ratios match placement table'`: decode each home PNG (`rootBundle` + `instantiateImageCodec` in `tester.runAsync`) and compare it with the table's constants.
  - `'reduce motion stops idle sway'`: `pumpAndSettle` completes.
  - `'wind-down stills and dims playroom'`: `windDownActive: true`; `pumpAndSettle` completes, the tint opacity is > 0, and a toy tap still fires.
  - `'press-lift drops on cancel'`: `startGesture`, then `moveBy` off the hit box, then `up`. `onSelectWorld` is not called, and the art transform is back at identity (with `reduceMotion: true`).
- **`test/ui/playbox_app_test.dart`** (new tests)
  - `'two-finger toy tap enters exactly one world'`: two simultaneous pointers on Fire Station and Dig Site. Expect one entry sound and one stage after the fade.
  - `'fade hides outgoing at midpoint'`: 256 ms after a toy tap (one frame past the midpoint, so it is not flaky), the outgoing Home Hub's `FadeTransition` opacity is ≤ 0.01.
  - `'incoming home ignores taps until visible'`: while the Home Hub is settled, record `final digCenter = tester.getCenter(find.bySemanticsLabel('Dig Site'))`. Enter Fire Station, pump the fade, then return home. About 100 ms into the return fade, call `tester.tapAt(digCenter)`. The semantics finder can't be used at that point, because Home's opacity is 0 and `FadeTransition` drops semantics at alpha 0. Expect no entry sound and no stage. This is discriminating: `activeWorld` is null then, so the §4 guard can't be what stops the tap; only the `IgnorePointer` can.
  - `'toys become tappable again after returning home'`: return home, pump the fade, tap a toy, and expect the stage to be entered.
  - `'reduce motion swaps instantly'`: `tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(reduceMotion: true)` (clear it in `addTearDown`). After a toy tap plus `pump()`, exactly one screen child is present.

## Technical Considerations

- **Architecture.** This is UI-only work plus one controller guard. No new package, no new state-management approach (it stays `ChangeNotifier` + `ListenableBuilder`), and no new persisted keys.
- **Performance.**
  - One repeating controller drives five small `RepaintBoundary` rotations, and it is stopped during Reduce Motion and Wind-Down.
  - The `FadeTransition` over a Flame `GameWidget` uses a `saveLayer` for 480 ms. Watch for jank on device (manual step 3).
  - Precaching avoids a blank first Home Hub frame.
- **Accessibility.** Labels are unchanged, the outgoing screen is excluded from semantics, and iOS Reduce Motion is honored through `AccessibilityFeatures.reduceMotion` (confirmed from the Flutter 3.47.8 source).
- **Security.** Not applicable; the app is offline and adds no I/O.

## Success Criteria

```success-criteria
GOAL: Playbox launches into the approved Sunlit Playroom Home Hub with toys resting on the shelf and rug, fades warmly to and from every destination (instantly under Reduce Motion), and uses storybook chrome and a parchment Parent Corner, with all playtested behavior intact.

SUCCESS CRITERIA:
- Analyzer reports zero issues | verify: fvm flutter analyze
- Full unit/widget suite passes | verify: fvm flutter test
- Named new tests exist (so name filters below can't silently select nothing) | verify: grep -q "'places toys on shelf and rug'" test/ui/home_hub_view_test.dart && grep -q "'playroom hit targets'" test/ui/home_hub_view_test.dart && grep -q "'reduce motion stops idle sway'" test/ui/home_hub_view_test.dart && grep -q "'wind-down stills and dims playroom'" test/ui/home_hub_view_test.dart && grep -q "'two-finger toy tap enters exactly one world'" test/ui/playbox_app_test.dart && grep -q "'reduce motion swaps instantly'" test/ui/playbox_app_test.dart && grep -q "'incoming home ignores taps until visible'" test/ui/playbox_app_test.dart && grep -q "'enterWorld is ignored while a world is active'" test/controllers/playbox_controller_test.dart
- A screen fading in ignores taps until it is visibly present | verify: fvm flutter test test/ui/playbox_app_test.dart --plain-name 'incoming home ignores taps until visible'
- Toys match the approved placement on shelf and rug | verify: fvm flutter test test/ui/home_hub_view_test.dart --plain-name 'places toys on shelf and rug'
- Hit targets never overlap each other or the Parent Gate, meet minimum size, and the inflated margin is tappable at 4 viewports | verify: fvm flutter test test/ui/home_hub_view_test.dart --plain-name 'playroom hit targets'
- Reduce Motion and Wind-Down stop idle sway; Wind-Down dims | verify: fvm flutter test test/ui/home_hub_view_test.dart --plain-name 'reduce motion stops idle sway' && fvm flutter test test/ui/home_hub_view_test.dart --plain-name 'wind-down stills and dims playroom'
- Two-finger taps and re-entry enter exactly one world | verify: fvm flutter test test/ui/playbox_app_test.dart --plain-name 'two-finger toy tap enters exactly one world' && fvm flutter test test/controllers/playbox_controller_test.dart --plain-name 'enterWorld is ignored while a world is active'
- iOS Reduce Motion makes the swap instant | verify: fvm flutter test test/ui/playbox_app_test.dart --plain-name 'reduce motion swaps instantly'
- iPad walkthrough across all 5 destinations stays green | verify: fvm flutter test -d flutter-tester integration_test/ipad_walkthrough_test.dart
- Launch image resource matches the 180pt asset | verify: grep -q 'name="LaunchImage" width="180" height="180"' ios/Runner/Base.lproj/LaunchScreen.storyboard
- App Store icon is 1024px and opaque | verify: sips -g pixelWidth -g hasAlpha ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-1024x1024@1x.png | grep -q 'pixelWidth: 1024' && sips -g hasAlpha ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-1024x1024@1x.png | grep -q 'hasAlpha: no'
- Visual and toddler sign-off on device | verify: manual 1. Run on the iPad. 2. Confirm the shelf toys sit on the plank and the rug toys on the rug, matching .scratch/playbox-phase-3-polish/pilot/preview_playroom_home.png (the in-world fire truck and flames look slightly stretched until ticket 04; that is known). 3. Tap each toy: a smooth cream fade in; hold Home for 0.8s: a cream fade back; no stutter. 4. Open Parent Corner: a parchment card, and every control still works. 5. Hand the iPad to your child for about 10 minutes and watch for missed toy taps or moments where the screen seems stuck mid-fade. Optional: turn on Settings > Accessibility > Motion > Reduce Motion (no sway, instant swap); delete and reinstall the app (cream launch screen with the toy-box emblem).

NON-GOALS:
- Any ambient, chime, or voice audio, and the Ambient Soundscapes setting/toggle (ticket 06).
- Resizing the in-world sprite boxes for the new fire truck, airplane, excavator and flames aspect ratios (ticket 04).
- Dig Site chrome (VehicleSwitcherBar, DriveControlPad, VehicleActionButton) restyle (ticket 04).
- Rive actor slots (ticket 03); Stage 2 art generation (tickets 04/05).
- Moving or resizing the Parent Gate; deleting lib/prototype/ (ticket 07).

VERIFICATION COMMAND: grep -q "'places toys on shelf and rug'" test/ui/home_hub_view_test.dart && grep -q "'playroom hit targets'" test/ui/home_hub_view_test.dart && grep -q "'reduce motion stops idle sway'" test/ui/home_hub_view_test.dart && grep -q "'wind-down stills and dims playroom'" test/ui/home_hub_view_test.dart && grep -q "'two-finger toy tap enters exactly one world'" test/ui/playbox_app_test.dart && grep -q "'reduce motion swaps instantly'" test/ui/playbox_app_test.dart && grep -q "'incoming home ignores taps until visible'" test/ui/playbox_app_test.dart && grep -q "'enterWorld is ignored while a world is active'" test/controllers/playbox_controller_test.dart && fvm flutter analyze && fvm flutter test && fvm flutter test -d flutter-tester integration_test/ipad_walkthrough_test.dart && grep -q 'name="LaunchImage" width="180" height="180"' ios/Runner/Base.lproj/LaunchScreen.storyboard && sips -g pixelWidth ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-1024x1024@1x.png | grep -q 'pixelWidth: 1024' && sips -g hasAlpha ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-1024x1024@1x.png | grep -q 'hasAlpha: no'
```

## Success Metrics

- The baseline on 2026-12-07 was 141 unit and widget tests plus 1 integration test, all green. After this ticket, everything is green and the count is higher.
- The device check (steps 2–5) passes. A single geometry-nudge round is acceptable, since the shelf placement was corrected once before.

## Dependencies & Risks

- **Build location.** The build runs in the main worktree on `feat/playbox-phase-3-polish`, on top of checkpoint `b197d32`. A failed build reverts cleanly to that commit.
- **The fade changes test timing in two clock domains.** Mitigation: the shared `pumpStorybookFade` helper, plus the full list of affected call sites in §8 and the re-search grep.
- **Stale fade status.** If the fade wrapper reads `animation.status` without listening, the toys go dead permanently. Mitigation: the wrapper must extend `AnimatedWidget`, and the `'toys become tappable again after returning home'` test catches regressions.
- **Geometry drift from a replaced or trimmed PNG.** Mitigation: the aspect-ratio test.
- **Letterbox bars are flat color bands, not painted texture.** On the 11-inch iPads they are about 43 px each side. Checked on device in step 2; if they look wrong, the follow-up is extending the backdrop art.
- **Outgoing Flame stage ticks for up to 480 ms.** Accepted (see §3).

## Stress-test changes (2026-12-07)

**Added:**

- Reduce Motion now uses `AccessibilityFeatures.reduceMotion`. The `MediaQuery` flag the first draft relied on is not set by iOS; that assumption was refuted.
- The fade wrapper is an `AnimatedWidget`.
- Unique serial switcher keys.
- `StackFit.expand`.
- An opaque, non-rotating hit box.
- Every affected test file and line range, plus the shared fade helper.
- Placement tests now run with sway off and assert against the table. The first draft's toy-to-toy tolerance failed by arithmetic.
- A fix for the `sprite_assets_test` `Image` count.
- A full-screen Wind-Down tint.
- Wall, baseboard and floor letterbox bars.
- The layer order.
- Fade-behavior tests: midpoint, re-tappable, instant.
- Exact test names, plus a grep guard against empty `--plain-name` selections.
- The icon width check.
- A 10-minute toddler playtest.

**Cut:**

- The Ambient Soundscapes toggle, moved to ticket 06 (user decision).
- `TickerMode`: confirmed to have no effect on Flame's loop.
- The mandatory Reduce Motion and reinstall device checks; these are now optional.

**Accepted:**

- The outgoing Flame stage ticks for ≤ 480 ms.
- Flat-color letterbox bars, pending the device check.
- Dig Site chrome stays Material until ticket 04.

## References & Research

- Approved mock (committed): `.scratch/playbox-phase-3-polish/pilot/home-shelf-fix-mock.html`; preview: `.scratch/playbox-phase-3-polish/pilot/preview_playroom_home.png`.
- Current code:
  - hub: `lib/ui/home_hub_view.dart:8`
  - shell: `lib/ui/playbox_app.dart:97`
  - hold button: `lib/ui/hold_ring_button.dart:7`
  - controller: `lib/controllers/playbox_controller.dart:26`
  - Parent Corner: `lib/ui/parent_corner_overlay.dart:5`
- Flutter 3.47.8 sources:
  - `widgets/animated_switcher.dart:255-404`: `transitionBuilder` is not re-invoked when the animation status changes (it is re-invoked only on parent rebuilds or when the builder's identity changes), so the wrapper must listen. Pass a stable, static or tear-off `transitionBuilder`.
  - `widgets/media_query.dart:666-669` (iOS Reduce Motion is not `disableAnimations`)
  - `flutter_test/lib/src/window.dart:23` (`FakeAccessibilityFeatures`), `:759` (`accessibilityFeaturesTestValue`)
- flame 1.38.2: `lib/src/game/game_loop.dart:18` (raw `Ticker`).
- Verify script: `tool/verify.sh`.
