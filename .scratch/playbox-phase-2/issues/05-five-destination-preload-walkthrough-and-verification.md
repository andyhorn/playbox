# 05: Full 5-destination preload, iPad walkthrough integration, and final verification

**What to build:** Remove any temporary Ticket 01 stage routing placeholders once **Airplane Sky**, **Shape Sorter**, and **Move & Go** have all landed, verify complete bundled sprite and offline audio asset coverage across all five destinations with zero network/ad dependencies, and extend the landscape iPad walkthrough integration test so all five Playbox experiences are verified end-to-end alongside the **Home Hub**, **Parent Gate**, **Parent Corner**, **Quiet Mode**, and **Wind-Down**.

**Blocked by:** 02: Airplane Sky World, 03: Shape Sorter Activity, 04: Move & Go Activity

**Status:** ready-for-agent

- [ ] No placeholder or stub stages remain in the destination stage router; all five destinations (**Fire Station**, **Dig Site**, **Airplane Sky**, **Shape Sorter**, and **Move & Go**) route directly to their full play stages.
- [ ] Bundled sprite asset and offline audio verification suites confirm every active **Home Hub** card PNG, stage sprite PNG, and sound/spoken-voice RIFF/WAVE `.wav` cue resolves cleanly offline with zero network, ad, or external URL entries in manifests.
- [ ] The landscape iPad walkthrough integration test exercises launching and returning from all five destinations from the 5-tile **Home Hub** while confirming core shell guarantees (0.8-second Home hold, 3-second **Parent Gate**, **Parent Corner**, **Quiet Mode**, and **Wind-Down**).
- [ ] `fvm flutter analyze` reports zero issues and the full `fvm flutter test` suite passes cleanly across the entire repository.
