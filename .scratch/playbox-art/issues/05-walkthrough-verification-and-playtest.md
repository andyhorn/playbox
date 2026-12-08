# 05 — Walkthrough, Verification & Toddler Playtest

Status: needs-triage
Blocked by: 01, 02, 03, 04

## Goal
Prove the Art Corner works end to end and suits the child's hands.

## Scope
- **Walkthrough.** Extend `integration_test/ipad_walkthrough_test.dart` with:
  - playroom → Easel Toy → Art Corner;
  - Tracing: drag one item to completion;
  - Dots: tap one picture to completion;
  - Home hold back, twice;
  - Parent Gate, Quiet Mode and Wind-Down inside the Art Corner.
- **On-device check:**
  - corridor width and dot size feel right;
  - no stuck states;
  - the art matches the Phase 3 style.
- **Toddler playtest,** about 10 minutes.

## Acceptance
- `fvm flutter analyze`, `fvm flutter test` and the walkthrough all exit 0. Paste their output here.
- The playtest is recorded here. It passes when both of these hold:
  - the child finishes at least two tracing items and two dot pictures with no stuck states;
  - the parent notices no repeated drift frustration.

  If it fails, the feedback becomes new tickets, for example widening the corridor.
