# Activity feel-test prototype (Count Play drag & Letter Find pacing)

Type: prototype
Status: resolved
Blocked by: 09

## Question

Before finalizing `.scratch/playbox-v2-letters-numbers/spec.md`, build a quick throwaway iPad feel-test prototype using the rendering architecture selected in [Rendering architecture for Activities (Flame canvas vs Flutter widgets)](./09-activity-rendering-architecture.md) to validate the highest-risk age-3 ergonomic details from [Concrete v2 Activity lineup and interaction loops](./07-v2-activity-lineup-and-core-loops.md):

1. **Count Play pure-drag ergonomics:** Does dragging up to 10 props from a 2×5 grid into an oversized **Drop Zone** (dump truck bed / basket) feel effortless for coarse age-3 motor control and palm resting? What magnetic snap radius, prop size/gutter, partial-drop spring-back speed, and tap-wiggle hint motion feel warm and obvious?
2. **Find-stage pacing & targets:** Do the 3 centered **Choice Tiles**, top-center pulsing Speaker button, progressive Miss 1 / Miss 2 / Miss 3+ visual cues, and ~0.8–1.0s post-voice auto-advance + 5-prompt mini-round finale feel calm and unmistakable on landscape iPad?

## Comments

- **2026-12-06 (Unblocked):** [Rendering architecture for Activities (Flame canvas vs Flutter widgets)](./09-activity-rendering-architecture.md) is now resolved with **All-Flame** (`PlayboxActivityGame` at `1366×1024` inside a shared Flutter `ActivityStageView` shell with `HomeHoldButton` + top-center Speaker button). Prototype **Count Play** drag/snap/spring-back/tap-wiggle directly on Flame (`DragCallbacks` + `_activePointerId` + `PaddedHitbox` + `MoveEffect`/`RotateEffect`, with Flame components owning `1366×1024` layout/snap geometry) and **Letter Find** 3-tile pacing on Flame `PositionComponent` + `TextPainter` tiles.
- **2026-12-06 (Cross-ref from `12`):** [Typography and 26-item US-phonics anchor-icon catalog](./12-typography-and-anchor-icon-catalog.md) locked **Andika Bold 700** (open-top `4`), uniform ivory `#FFFDF7` **Choice Tiles** with `#1E293B` ink (`~136–152pt` single glyphs, `~108–116pt` `Aa` pairs, `~128–144pt` **Count Play** counter), and reusable v1 props (`traffic_cone.png`, `fire_hydrant.png`, `tabby_cat.png`, `fire_truck.png`) for the prototype's **Count Play** 2×5 drag test.

## Answer

Validated in the throwaway Flame/Flutter prototype (`lib/prototype/activity_feel_prototype_main.dart`) on 2026-12-10: the **Balanced** default settings feel good and are locked as the baseline for `.scratch/playbox-v2-letters-numbers/spec.md`:

- **Count Play pure-drag ergonomics (virtual `1366×1024` stage):**
  - **Layout:** `Top → Bottom` (`CountPlayLayout.topToBottom`) — up to 10 props in a 2×5 grid above the oversized **Drop Zone**.
  - **Snap & sizing:** `80px` magnetic snap margin around the **Drop Zone**, `122px` prop size, `28px` grid gutter, `30px` shared `PaddedHitbox` padding.
  - **Recovery & hints:** `320ms` partial-drop spring-back, `Playful` tap-wiggle hint (`30px` hop distance, `0.22 rad` tilt).
- **Find-stage pacing & targets (virtual `1366×1024` stage):**
  - **Choice Tiles:** `260px` tile size, `64px` tile gutter, `30px` `PaddedHitbox` padding, top-center pulsing Speaker button.
  - **Pacing:** `900ms` post-voice auto-advance delay, `350ms` bounce debounce, progressive Miss 1 / Miss 2 / Miss 3+ visual cues, and 5-prompt mini-round finale.
