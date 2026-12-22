# Triage — PR #64 (`feature/dig-site-dump-truck`)

Source: code review in conversation (16 findings, 14 entries)
Verdicts: 0 necessary · 5 beneficial · 2 defer · 7 discard · 0 needs your call
Rule set: workflow:triage · 2026-12-22

## Beneficial

### T1 · STD-01 · `adr/0002-cover-camera` · B1 Cheap and material · high
- **Claim:** `DigSiteGame` uses `createCoverStageCamera()`, contradicting ADR 0002's statement that *"Every other World and Activity keeps the shared fixed, letterboxed camera."*
- **Truth:** confirmed — `lib/flame/dig_site_game.dart:48,120` uses `createCoverStageCamera()` and `applyCoverStageZoom(camera, size)`.
- **Consequence:** ADR 0002 now misstates repo behavior for future contributors.
- **Scope:** introduced. **Cost:** trivial (amend ADR 0002 or add a short note/ADR 0003).
- **Source:** reviewer Hard violation; triage downgrades to Beneficial because the owner explicitly chose cover framing in this session.

### T2 · STD-02 · `docs/rive-contracts-stale` · B1 Cheap and material · high
- **Claim:** `docs/rive-contracts.md` still documents Excavator, Dump Truck, and Crane under deleted `ConstructionVehicleComponent` / `ConstructionController`.
- **Truth:** confirmed — `docs/rive-contracts.md:72-80` references `construction_vehicles.dart` and `ConstructionController.*`.
- **Consequence:** misleading authoring contract for future `.riv` work.
- **Scope:** introduced. **Cost:** trivial.
- **Source:** reviewer Hard violation; triage rates Beneficial since no code/test gate fails.

### T3 · STD-04 · `smell/duplicated-code` · B1 Cheap and material · high
- **Claim:** The truck center offset formula `ground.dy - size.height / 2` is duplicated in `onLoad` and `_syncTruckSlot`.
- **Truth:** confirmed — `lib/flame/dig_site_game.dart:175-178` and `:232-233`.
- **Consequence:** anchor math could drift if one site is edited.
- **Scope:** introduced. **Cost:** trivial.
- **Source:** reviewer Judgement call; triage agrees.

### T4 · STD-05 · `smell/primitive-obsession` · B3 Risk removal · high
- **Claim:** `DigSiteEffectEvent.variant` is a bare `int` (`_completedLoads % 3`) driving a `switch` with a `default:` branch.
- **Truth:** confirmed — `lib/controllers/dig_site_controller.dart:49` and `lib/flame/dig_site_game.dart:322-358`.
- **Consequence:** low risk, minor readability/exhaustiveness improvement.
- **Scope:** introduced. **Cost:** trivial.
- **Source:** reviewer Judgement call; triage agrees.

### T5 · STD-07 · `cleanup/dead-constants` · B1 Cheap and material · high
- **Claim:** `excavatorSprite`, `craneSprite`, `dirtMoundSprite`, `blockPadSprite`, and `digSiteTree` remain defined in `lib/worlds/world_assets.dart` after leaving `digSiteSpriteFiles`/`digSiteImageAssetPaths`.
- **Truth:** partially confirmed — `excavatorSprite`, `dirtMoundSprite`, `blockPadSprite`, and `digSiteTree` are unused in `lib/` and `test/`; `craneSprite` is still referenced by `test/ui/sprite_assets_test.dart:164`.
- **Consequence:** minor dead-code confusion (leave `craneSprite` alone unless also updating that test).
- **Scope:** introduced. **Cost:** trivial.
- **Source:** reviewer Cleanup; triage agrees (scoped to the 4 truly unused constants).

## Defer

### T6 · SPEC-02 · `spec/painted-art-variants` · F3 Out of scope · high
- **Claim:** Boulders are procedural paths and truck variants use a runtime `ColorFilter.matrix` hue shift instead of `agy`-painted art.
- **Truth:** confirmed — `lib/flame/dig_site_components.dart:150-296`.
- **Consequence:** polish gap vs. full `#58` spec; does not block the functional PR.
- **Scope:** outside this PR (separate art pass). **Cost:** moderate.

### T7 · SPEC-03 · `spec/borrowed-audio-cues` · F2 Bigger than the change · high
- **Claim:** `DigSiteController` borrows existing cues (including `blockKnock` for both crack and break) and lacks a dedicated drive-off sound.
- **Truth:** confirmed — `lib/controllers/dig_site_controller.dart:369,382,396,398,423,425,526,539`.
- **Consequence:** audio cues feel less distinct until new approved WAV assets are recorded/imported.
- **Scope:** outside this PR (audio asset pass). **Cost:** moderate.

## Discard

### T8 · STD-06 · `smell/speculative-generality` · D1 Refuted · high
- **Claim:** `RiveBoolSync('facingRight', () => true)` and `RiveBoolSync('isTipping', () => false)` in `DigSiteGame` are speculative stubs.
- **Truth:** refuted — `RiveActorSlot` (`lib/flame/rive_actor_slot.dart:72`) asserts `_syncsMatchContract()`. Removing them throws an assertion error in debug/tests unless `RiveActorContracts.dumpTruck` itself changes.
- **Scope:** introduced. **Cost:** n/a.

### T9 · SPEC-08 · `spec/quiet-mode-audio` · D1 Refuted · high
- **Claim:** `DigSiteController` does not soften sound cues in Quiet Mode (`trafficConeBeep` plays at default `volume: 1.0`).
- **Truth:** refuted — `RoutedAudioPort` (`lib/ports/routed_audio_port.dart:9-40`) already scales all `SoundIntensity.standard` cues to `0.65 × masterVolume` in Quiet Mode globally.
- **Scope:** introduced. **Cost:** n/a.

### T10 · SPEC-01 · `spec/vehicle-picker-removed` · D3 Intentional · high
- **Claim:** Vehicle picker and Excavator/Crane were removed despite `#58` saying *"The vehicle picker stays."*
- **Truth:** confirmed, intentional — owner explicitly selected "Dump Truck only — replace the Dig Site game with the boulder-breaking Load game" in this session.
- **Scope:** introduced. **Cost:** n/a.

### T11 · SPEC-04 · `spec/idle-wobble` · D3 Intentional · high
- **Claim:** Open Q3 idle boulder wobble proposal is not implemented.
- **Truth:** confirmed, intentional — `#58` lists it only as an open proposal.
- **Scope:** introduced. **Cost:** n/a.

### T12 · SPEC-05 · `spec/premature-build` · D3 Intentional · high
- **Claim:** Build started before `#58`'s child playtest pass mark.
- **Truth:** confirmed, intentional — owner directed implementing and opening PR #64 after trying the simulator.
- **Scope:** introduced. **Cost:** n/a.

### T13 · SPEC-06 · `spec/backdrop-and-icon` · D3 Intentional · high
- **Claim:** Slate & Timber quarry backdrop and Dump Truck Home Hub icon are outside `#58`.
- **Truth:** confirmed, intentional — both were explicitly requested by the owner in this session.
- **Scope:** introduced. **Cost:** n/a.

### T14 · STD-03 · `adr/0001-controller-rive-import` · D5 Preference · high
- **Claim:** `DigSiteController` imports `rive_actor_contracts.dart` solely for `dumpTruck.artboardSize`.
- **Truth:** confirmed — `lib/controllers/dig_site_controller.dart:10,189`.
- **Consequence:** none beyond style; `artboardSize` is a pure `Size` constant with no Rive runtime dependency.
- **Scope:** introduced. **Cost:** trivial.

## Handoff

| T | Finding | Why it still needs you | Proposed options |
|---|---------|------------------------|------------------|
| T1 | STD-01 | Amend ADR 0002 to include Dig Site cover camera? | Amend · Leave as-is |
| T2 | STD-02 | Update `docs/rive-contracts.md` for new Dig Site files? | Update · Leave as-is |
| T3 | STD-04 | Extract `_truckCenterPosition()` helper in `DigSiteGame`? | Extract · Leave as-is |
| T4 | STD-05 | Replace celebration `int variant` with an enum? | Convert · Leave as-is |
| T5 | STD-07 | Remove 4 dead sprite constants from `WorldAssets`? | Remove · Leave as-is |
