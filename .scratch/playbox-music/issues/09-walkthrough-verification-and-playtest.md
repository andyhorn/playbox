# 09 — Walkthrough, Verification & Toddler Playtest

Status: needs-triage
Blocked by: 03, 04, 05, 06, 07, 08

## Goal
Prove the Music Corner works end to end and feels right in the child's hands.

## Scope
- Extend `integration_test/ipad_walkthrough_test.dart`: playroom, then Music Toy, then Music Corner, then each instrument (free-play taps and one guided song step), then the Home hold back. Also cover Parent Gate, Quiet Mode and Wind-Down inside the Music Corner.
- Run `fvm flutter analyze`, `fvm flutter test`, and the walkthrough, all green.
- On-device check: latency feel, no stuck fades, and the corner art matches the Phase 3 style.
- Toddler playtest of about 10 minutes: free play on each instrument and at least one guided song. Record the feedback here.

## Acceptance
- `fvm flutter analyze`, `fvm flutter test`, and `fvm flutter test -d flutter-tester integration_test/ipad_walkthrough_test.dart` all exit 0. Paste the output into this ticket.
- The walkthrough covers the full path:
  - Music Toy, then Music Corner;
  - each instrument: a free-play tap and one guided step;
  - the Home hold back to the Music Corner, then to the playroom;
  - Parent Gate, Quiet Mode and Wind-Down inside the Music Corner.
- The playtest is recorded here. It passes if both hold:
  - the child plays each instrument and finishes, or clearly attempts, one guided song;
  - no stuck fades or states, and no missed taps the parent notices.
  Feedback that fails these becomes new tickets.
