# 01 — Move & Go: environment doesn't reach the left/right screen edges

Status: resolved
Type: bug

## Problem
In the Move & Go Activity, the environment art does not extend to the left and right edges of the screen.

## Acceptance
- Backdrop and ground fill the full width on every supported iPad aspect ratio (no bars or bare background at the sides).
- Runner, arrows and plane positioning are unaffected.

## Notes
- Verify cause first (likely the fixed 1366×1024 virtual canvas letterboxing vs. backdrop sizing); use `systematic-debugging` if unclear.

## Comments
- Resolved in `c154304` on `main`: switched `MoveAndGoGame` from `FixedResolutionViewport` clipping to a full-screen `CameraComponent` with centered `Viewfinder` zoom scaling, and extended `AdventurePathBackdrop` (meadow, sidewalks, clouds, hills, and city skyline) to cover `camera.visibleWorldRect`.
