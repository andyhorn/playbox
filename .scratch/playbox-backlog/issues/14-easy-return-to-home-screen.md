# 14 — Navigation: make it easy for players to get back to the Home Screen

Status: resolved
Type: feature (ux)

## Goal
Ensure players (including a 3-year-old) can easily return to the Home Screen from any world or activity.

## Problem
Currently, returning home uses `HomeHoldButton` (`lib/ui/home_hold_button.dart`), which requires a sustained hold gesture and can be hard for a young child to discover or complete reliably.

## Details
- Make getting back to the Home Screen effortless and intuitive from any stage (`world_stage_view.dart` and activity stages).
- Consider whether a simple tap (with an obvious home icon/visual) or a much shorter/forgiving interaction should replace or supplement the hold ring, while still avoiding accidental exits during play.

## Open questions
- Single tap vs. brief hold vs. corner placement / confirmation?
- Should Parent Corner settings affect how the Home button behaves, or should it always be a quick tap for the child?

## Comments
- Resolved in `9d5b014` on `main`: replaced `HomeHoldButton` (`0.8s` press-and-hold) with a toddler-friendly two-tap `HomeButton` (`lib/ui/home_button.dart`) backed by `TapConfirmController` (`lib/controllers/tap_confirm_controller.dart`). The first tap arms the button for 3 seconds with a warm marigold highlight, draining terracotta countdown ring, and gentle bounce (respecting Reduce Motion); a second tap within 3 seconds returns to the Home Hub, while accidental single taps, drag-offs, and simultaneous multi-touch slaps do not exit. Verified with `tool/verify.sh` (`fvm flutter analyze` 0 issues, 236/236 tests passing).
