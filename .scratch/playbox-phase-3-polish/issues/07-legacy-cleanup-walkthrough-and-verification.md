# 07 — Legacy Prototype Cleanup, Walkthrough & Full Verification

Status: ready-for-agent
Blocked by: 02, 04, 05, 06

## Goal
Remove leftover legacy prototype files, update `GLOSSARY.md` if needed, and run full verification across all 5 destinations, assets, audio chunks, Rive fallbacks, and headless iPad walkthrough.

## Scope
- Delete `lib/prototype/` and unreferenced v1 PNGs (`assets/images/fire_hydrant.png`, `assets/images/tabby_cat.png`, `assets/images/traffic_cone.png`).
- Update `test/ui/sprite_assets_test.dart`, `test/ports/bundled_audio_port_test.dart`, and `integration_test/ipad_walkthrough_test.dart` for all new artwork, ambient beds, spoken clips, and Playroom Home Hub interactions.
- Verify `fvm flutter analyze`, `fvm flutter test`, and `fvm flutter test -d flutter-tester integration_test/ipad_walkthrough_test.dart` all pass with zero warnings.
