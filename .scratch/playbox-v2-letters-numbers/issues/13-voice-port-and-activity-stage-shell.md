# 13: VoicePort, bundled Andika font, and shared ActivityStageView shell

**What to build:** Bundle **Andika Bold 700** (with open-top `4`), introduce the single-channel interruptible `VoicePort` with Quiet Mode (~65% Master Volume) attenuation and a local-override seam, add `ActiveDestination` navigation on `PlayboxController`, and build the shared `ActivityStageView` + `PlayboxActivityGame` (`1366×1024`) shell with `HomeHoldButton`, top-center pulsing Speaker button, and `NightSkyComponent` Wind-Down dimming.

**Blocked by:** None (can start immediately; coordinate with Phase 3 ticket 06 on shared audio/`ParentCorner` seams if running concurrently)

**Status:** ready-for-agent

- [ ] **Andika Bold 700** is bundled with open-top `4` enabled and renders cleanly in Flame `TextPainter` and Flutter text styles.
- [ ] Single-channel `VoicePort` plays and interrupts spoken clips cleanly on iOS `.ambient`, applies `masterVolume × (quietMode ? 0.65 : 1.0)` attenuation, and exposes a local-file override seam.
- [ ] `PlayboxController` routes between **Home Hub**, **Worlds**, and **Activities** via a sealed `ActiveDestination` without breaking existing **World** navigation.
- [ ] `ActivityStageView` + `PlayboxActivityGame` (`1366×1024`) renders a minimal smoke-test Activity with `0.8s` `HomeHoldButton` exit, top-center pulsing Speaker replay button, and Wind-Down `Nightness` dimming (`0 → 1`) with sleepy tap reaction.
- [ ] Unit/widget/Flame tests cover `VoicePort` interruption/Quiet Mode scaling, `ActiveDestination` routing, and `ActivityStageView` shell behavior.
