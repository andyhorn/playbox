# Rendering architecture for Activities (Flame canvas vs Flutter widgets)

Type: grilling
Status: resolved
Blocked by: 01, 07

## Question

`docs/adr/0001-flame-play-canvas.md` renders **Worlds** in a Flame 2D `GameWidget` canvas while keeping the **Home Hub** and **Parent Corner** in Flutter widgets. Given [Activity theming and relationship to Worlds](./01-activity-theming-and-world-relationship.md) and [Concrete v2 Activity lineup and interaction loops](./07-v2-activity-lineup-and-core-loops.md), should v2 **Activities** render inside the Flame canvas, in standard Flutter widgets, or via a hybrid — and how should pure-Dart **Activity** controllers sit beside `WorldController`? Evaluate whether this choice warrants `docs/adr/0002-...` (hard to reverse, surprising without context, genuine trade-off).

## Answer

### 1. Rendering Engine: All-Flame Canvas Inside a Flutter Shell
All 3 v2 **Activities** (**Letter Find**, **Number Find**, **Count Play**) render on a **Flame 2D `GameWidget` canvas** (`PlayboxActivityGame`) using `CameraComponent.withFixedResolution(width: 1366, height: 1024)` — keeping one consistent play-canvas architecture across both **Worlds** and **Activities** (continuing `docs/adr/0001-flame-play-canvas.md`).

- **Seamless clean backdrops:** Because **Activities** use solid warm/pastel backdrops (and `#0D1B2A` night sky during **Wind-Down**), `FlameGame.backgroundColor()` fills modern wider iPad aspect ratios (e.g., 1.43:1 iPad Air/Pro) edge-to-edge with zero visible pillarbox bars.
- **Flutter stays strictly for shell chrome:** `HomeHubView`, `ParentCornerOverlay`, `ParentGateButton` (top-right, `3.0s`), `HomeHoldButton` (top-left, `0.8s`), and the top-center pulsing Speaker button (single-tap **Prompt** replay, hidden/disabled during celebration input-lock and **Wind-Down** sleep) remain standard Flutter widgets with full `Semantics`.
- **Find Activities (**Letter Find**, **Number Find**):** Flame **Choice Tile** `PositionComponent`s draw oversized rounded elevated tiles (`Canvas.drawRRect` + shadow) with bundled offline typography via Flutter's `TextPainter` (identical HiDPI glyph rasterizer to `Text`), `PaddedHitbox` (+30pt), `playReactionTween` (`wobble` on Miss 1, golden glow/bounce on correct), `ParticleSystemComponent` sparkles, and an anchor-word/icon reveal component on **Letter Find** success.
- **Count Play:** Flame prop components reuse `DragCallbacks`, `_activePointerId` palm-tolerant drag tracking (matching `ToyComponent`), `PaddedHitbox` (+30pt), and `BundledSprite`, with `MoveEffect` for magnetic snap into the **Drop Zone** and gentle spring-back on outside release, `RotateEffect` for directional tap-wiggle hints, soft bounce on already-counted props, and a large live written numeral painted on canvas.
- **Shared `ActivityStageView` shell:** One shared Flutter `ActivityStageView` (mirroring `WorldStageView`) hosts `GameWidget<PlayboxActivityGame>` in a `Scaffold` + `Stack` alongside `HomeHoldButton` and the top-center pulsing Speaker button. `PlayboxActivityGame.update(double dt)` drives `controller.tick()` against the injected `Clock`.

### 2. Shared Flame Primitives (`lib/flame/`)
Generalize and reuse v1's existing Flame building blocks instead of duplicating them for **Activities**:
- Generalize `BundledSprite` in `lib/flame/padded_hitbox.dart` from `HasGameReference<PlayboxWorldGame>` to `HasGameReference<FlameGame>`.
- Extract `_NightSkyComponent` from `lib/flame/playbox_world_game.dart` into a public reusable `NightSkyComponent` shared by `PlayboxWorldGame` and `PlayboxActivityGame` (`HomeHubView` keeps a small standalone Flutter starry twilight backdrop for **Home Hub** **Wind-Down** per [Home Hub navigation for Worlds and Activities](./08-home-hub-navigation-for-worlds-and-activities.md)).
- Share `PaddedHitbox`, `playReactionTween`, and particle helpers (sparkle bursts, 5-prompt mini-round star/prop shower, rising sleepy `Zzz`s — visually toned down in **Quiet Mode**) across both **Worlds** and **Activities**.

### 3. Pure-Dart Activity Controller Seam (Beside `WorldController`)
Keep all **Activity** domain logic in pure-Dart `ChangeNotifier` controllers isolated from Flame components and completely decoupled from `WorldController`:
- **Two focused controllers sharing a common Activity session core:**
  - **`FindActivityController`** (parameterized for **Letter Find** and **Number Find**): owns shuffle-bag target sampling, mirror-safe distractor generation (`b/d`, `p/q`, `M/W`, `6/9`), 3 **Choice Tiles** state, Miss 1/2/3+ progressive spotlight, ~350ms bounce debounce, and **Letter Find** case / prompt-mode / anchor-reveal metadata.
  - **`CountPlayController`** (**Count Play**): stays **purely semantic and coordinate-free** — owns target `N`, prop IDs, `uncounted`/`counted` states, active drag/touch activity reporting (resetting the ~15s scheduled **Wind-Down** grace timer), already-counted prop bounce cues, and rotating prop/**Drop Zone** selection. Flame components own all `1366×1024` virtual slot positions (1–5 row/arc, 6–10 2×5 grid), **Drop Zone** placement, magnetic-snap geometry, and `MoveEffect`/`RotateEffect` tweens.
  - **Shared Activity session core:** Entry chime + immediate first spoken **Prompt**, 5-prompt mini-round counter + finale trigger, **Quiet Mode** flag, **Wind-Down** finish-current-prompt (~15s inactivity fallback) + sleeping stage + Wake Up fresh **Prompt**, celebration input-lock + ~0.8–1.0s post-voice auto-advance, idle nudge timing, injected `Clock` / `AudioPort` / `VoicePort` / `ParentSettingsController`, and a broadcast `ActivityEffectEvent` stream (mirroring `WorldController.effects`).

### 4. Top-Level Navigation (`PlayboxController`)
Replace `WorldDefinition? _activeWorld` on `PlayboxController` with a **typed sealed `ActiveDestination`** (`ActiveWorld(WorldDefinition)` | `ActiveActivity(ActivityDefinition)`, with `null` representing the **Home Hub**), exposing `enterWorld(WorldId)`, `enterActivity(ActivityId)`, and `returnToHomeHub()`. This enforces "at most one active destination" at the type level and lets `PlayboxApp` switch exhaustively across `HomeHubView`, `WorldStageView`, and `ActivityStageView`.

### 5. ADR & Glossary Outcome
- **No ADR `0002` needed:** Rendering **Activities** on Flame directly continues `docs/adr/0001-flame-play-canvas.md` with no surprising architectural shift. Leave `docs/adr/0001-flame-play-canvas.md` untouched as immutable v1 history.
- **No `GLOSSARY.md` changes needed:** All decisions use existing canonical terms; rendering/controller types are implementation details and stay out of `GLOSSARY.md`.
- **Unblocks:** [Activity feel-test prototype (Count Play drag & Letter Find pacing)](./11-activity-feel-test-prototype.md) and [Typography and 26-item US-phonics anchor-icon catalog](./12-typography-and-anchor-icon-catalog.md).

## Comments

- **2026-12-06 (Unblocked):** [Concrete v2 Activity lineup and interaction loops](./07-v2-activity-lineup-and-core-loops.md) is now resolved. Architecture must support: (1) **Letter Find** and **Number Find** with 3 oversized centered **Choice Tiles**, glow/wobble/sparkle celebrations, anchor-icon reveals, and a top-center pulsing Speaker button; (2) **Count Play** with exact `N` rotating Playbox props (`1–5` row/arc, `6–10` 2×5 grid) **pure-dragged** with generous magnetic snap, gentle spring-back, and tap-wiggle hints into rotating oversized **Drop Zone** containers alongside a live numeral; and (3) a 5-prompt mini-round star/prop shower finale plus starry **Wind-Down** sleep mode. Resolving this ticket also unblocks [Activity feel-test prototype (Count Play drag & Letter Find pacing)](./11-activity-feel-test-prototype.md) and [Typography and 26-item US-phonics anchor-icon catalog](./12-typography-and-anchor-icon-catalog.md).
