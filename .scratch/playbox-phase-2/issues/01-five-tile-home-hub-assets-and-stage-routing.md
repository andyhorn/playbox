# 01: 5-tile Home Hub, destination registry, offline voice/sprite assets, and stage routing seam

**What to build:** Upgrade the **Home Hub** from a 2-card row into a balanced, icon-only 5-destination landscape gallery for **Fire Station**, **Dig Site**, **Airplane Sky**, **Shape Sorter**, and **Move & Go**; register all five destinations with their palettes, entry audio, and bundled offline visual and spoken RIFF/WAVE voice assets; and wire the stage routing seam so all five destinations launch cleanly with the shared 0.8-second top-left Home hold button and unobstructed top-right 3-second **Parent Gate** while Tickets 02–04 build the three new play experiences in parallel.

**Blocked by:** None (can start immediately)

**Status:** ready-for-agent

- [ ] The **Home Hub** displays five large, icon-only picture tiles (**Fire Station**, **Dig Site**, **Airplane Sky**, **Shape Sorter**, and **Move & Go**) arranged in two balanced landscape rows (3 tiles on the top row, 2 centered tiles on the bottom row) with zero `Text` widgets anywhere on the child-facing **Home Hub**.
- [ ] Every **Home Hub** tile stays well clear of the top-right 3-second **Parent Gate** across both full iPad landscape (`1366×1024`) and compact landscape (`667×375`) viewports, and tapping any of the five tiles opens that destination without reading.
- [ ] Exiting any of the five destinations back to the **Home Hub** requires the same 0.8-second press-and-hold on the top-left Home ring, while the top-right 3-second **Parent Gate** remains unobstructed inside every destination.
- [ ] Clean, valid offline PNG assets are bundled for the three new **Home Hub** tiles (**Airplane Sky**, **Shape Sorter**, **Move & Go**) and the Airplane **Toy** sprite, and bundled sprite verification tests pass.
- [ ] Valid offline RIFF/WAVE `.wav` assets are bundled and wired through the audio routing port for the four spoken **Move & Go** directional **Prompts** (*"Go Left!"*, *"Go Right!"*, *"Jump Up!"*, *"Duck Down!"*) plus lightweight cues for **Airplane Sky** and **Shape Sorter**, all scaled by **Master Volume**, respecting **Quiet Mode**, and containing zero network permissions, ads, or external links.
- [ ] The stage router dispatches all five destinations cleanly (keeping **Fire Station** and **Dig Site** working identically and providing clean, Home-exiting, Wind-Down-safe stub stages for **Airplane Sky**, **Shape Sorter**, and **Move & Go** so Tickets 02, 03, and 04 can implement each independently without merge conflicts).
- [ ] Updated **Home Hub**, bundled audio, and bundled sprite tests pass, and `fvm flutter analyze` and `fvm flutter test` report zero issues.
