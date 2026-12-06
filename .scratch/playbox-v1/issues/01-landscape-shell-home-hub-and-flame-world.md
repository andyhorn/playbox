# 01: Landscape shell, Home Hub, and Flame World foundation

**What to build:** Launch Playbox straight into an icon-only, landscape-only **Home Hub** displaying large picture cards for **Fire Station** and **Dig Site** **Worlds**. Tapping a **World** card plays a signature sound and transitions into a Flame-backed **World** stage with a fixed virtual landscape coordinate space. Inside a **World**, holding the top-left Home icon for 0.8 seconds (shown with a visual fill ring) returns to the **Home Hub**, while brief accidental taps are ignored. Back the navigation, **World** stage, audio, clock, and settings seams with pure Dart controllers decoupled from Flame rendering, plus unit and widget tests.

**Blocked by:** None (can start immediately)

**Status:** ready-for-agent

- [ ] iOS orientation configuration is locked to landscape left and landscape right.
- [ ] App launches directly into the **Home Hub** with **Fire Station** and **Dig Site** **World** cards and zero text-heavy onboarding or external links.
- [ ] Tapping a **World** card plays a sound via the audio port and opens the Flame `GameWidget` **World** canvas scaled cleanly to a fixed virtual landscape viewport.
- [ ] Holding the top-left Home button for 0.8 seconds fills a visual progress ring and navigates back to the **Home Hub**; releasing early cancels without exiting.
- [ ] Pure Dart controller and Flutter widget tests verify **Home Hub** launch, **World** entry, and 0.8s Home hold behavior using fake clock/audio/store doubles.
