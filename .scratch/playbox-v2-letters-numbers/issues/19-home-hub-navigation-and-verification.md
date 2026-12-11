# 19: Home Hub two-row navigation and full iPad verification

**What to build:** Update **Home Hub** to the static two-row icon-only layout (2 wider scenic **World** cards on top clear of `ParentGateButton`, 3 clean-pastel **Activity** cards on bottom with live `A B C` / `1 2 3` mini tiles and `home_count_play.png`), wire starry twilight **Wind-Down** entry straight to sleeping stages across all 5 destinations, and run full analyzer, unit, and headless iPad walkthrough verification.

**Blocked by:** 15 (Letter Find), 16 (Number Find), 17 (Count Play), 18 (Parent Corner controls), and Phase 3 merged

**Status:** ready-for-agent

- [ ] **Home Hub** displays the static two-row icon-only layout with zero scrolling, minimum hit-target guarantees, and zero cross-mode gating between **Worlds** and **Activities**.
- [ ] **Wind-Down** dims **Home Hub** to its starry twilight palette and opens any of the 5 cards straight into its sleeping stage.
- [ ] `fvm flutter analyze`, `fvm flutter test`, and `fvm flutter test -d flutter-tester integration_test/ipad_walkthrough_test.dart` all pass with zero warnings across all **Worlds** and **Activities**.
