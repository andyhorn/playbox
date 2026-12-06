# 05: Multi-touch ergonomics, cohesive v1 assets, and verify suite

**What to build:** Polish Playbox v1 for real toddler iPad play: ensure resting a palm or second hand on the screen does not cancel active **Toy** drags, tune hitbox padding and drag-pairing forgiveness across both **Worlds**, replace any temporary placeholders with cohesive 2D sprites and bundled sound effects across the **Home Hub**, **Fire Station**, and **Dig Site**, and provide a single repo verify command (`flutter analyze` + `flutter test`) alongside a verified iPad simulator run.

**Blocked by:** 03: Fire Station World sandbox, 04: Dig Site World sandbox

**Status:** ready-for-agent

- [ ] Multi-touch input on the Flame **World** canvas allows a secondary touch/palm contact without interrupting an active **Toy** drag.
- [ ] Both **Worlds** and the **Home Hub** render cohesive 2D visual assets and play bundled offline sound effects with zero network calls, zero ads, and zero external links.
- [ ] Repo verify script passes `fvm flutter analyze` (zero issues) and `fvm flutter test` (all unit and widget tests green).
- [ ] App launches and runs cleanly on an iPad simulator in landscape orientation across **Home Hub**, **Fire Station**, **Dig Site**, **Parent Gate**, and **Parent Corner**.
