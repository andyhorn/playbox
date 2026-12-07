# 03 — Pluggable Rive Actor Slots & Flame Fallback Architecture

Status: ready-for-agent
Blocked by: 01

## Goal
Introduce clean pluggable Rive (`.riv`) actor slots for Playbox's 6 hero animated actors with documented state-machine contracts and seamless automatic fallback to our Warm Picture-Book Flame components when a `.riv` file is not yet present.

## Scope
- Verify offline `rive` / `flame_rive` compatibility with Flutter `3.47.8` & Flame `1.38.2` (zero runtime network calls).
- Define a reusable `RiveActorSlot` abstraction covering:
  1. `assets/rive/fire_truck.riv`
  2. `assets/rive/excavator.riv`
  3. `assets/rive/dump_truck.riv`
  4. `assets/rive/crane.riv`
  5. `assets/rive/airplane.riv`
  6. `assets/rive/move_runner.riv`
- Write `docs/rive-contracts.md` detailing exact artboard dimensions, state-machine names, and boolean/trigger inputs for authoring in Rive Editor.
- Add unit/widget tests verifying graceful fallback when `.riv` assets are absent and state forwarding when present.
