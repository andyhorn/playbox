# 02 — Playroom Home Hub, Storybook UI Chrome, App Icon & Launch Screen

Status: ready-for-agent
Blocked by: 01

## Goal
Implement the approved Warm Picture-Book Sunlit Playroom Home Hub, tactile painted-wood/cream UI chrome, warm cream scene transitions, custom iOS App Icon & Launch Screen, and a restyled storybook-parchment Parent Corner (the Ambient Soundscapes toggle moved to ticket 06).

## Scope
- Replace the 5-card Home Hub with the Sunlit Playroom Shelves & Rug layout (top wooden shelf: Airplane, Shape Sorter, Move & Go; lower woven rug: Fire Truck, Excavator; clear top-right Parent Gate; zero `Text`, gentle idle sway & soft press-lift feedback).
- Add warm cream storybook fade transition between Home Hub and destinations.
- Restyle `HomeHoldButton`, `ParentGateButton`, and the Move & Go arrow placed around the runner (amended 2026-12-08: only the prompted arrow is shown; amended 2026-12-07: Airplane Sky now flies by dragging, with no buttons) in tactile painted-wood / warm-cream chrome with warm-brown edges.
- Generate all iOS `AppIcon.appiconset` sizes from the approved `1024×1024` Storybook Wooden Toy-Box icon and update `LaunchImage.imageset` / `LaunchScreen.storyboard` to warm watercolor cream.
- Restyle `ParentCornerOverlay` as a warm storybook parchment card. (The persisted Ambient Soundscapes toggle moved to ticket 06 on 2026-12-07 so it ships with the audio it controls.)
- Plan: `docs/plan/2026-12-07-feat-playroom-home-hub-shell-polish-plan.md`.
