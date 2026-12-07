# 02: Airplane Sky World — follow-finger flight, sky targets, barrel roll, and Wind-Down

**What to build:** Build the complete **Airplane Sky** **World**—a bright, gently scrolling daytime sky where a cheerful Airplane **Toy** smoothly follows the child's finger with natural nose-pitch tilt, puffs apart drifting clouds, bursts floating stars and glowing rainbow rings with chimes and rainbow sparkles, performs a joyful barrel roll when tapped directly, tolerates resting palms, and transitions cleanly into a starry sleepy glide during **Wind-Down** (and back on **Wake Up**).

**Blocked by:** 01: 5-tile Home Hub, destination registry, offline voice/sprite assets, and stage routing seam

**Status:** ready-for-agent

- [ ] Opening **Airplane Sky** from the **Home Hub** presents a bright, scrolling daytime sky with a cheerful Airplane **Toy** already cruising smoothly and zero text on child-facing elements.
- [ ] Touching or dragging anywhere on the canvas smoothly steers the Airplane toward the finger with natural nose-pitch tilt up or down, while lifting the finger lets the Airplane keep gliding gently forward at its current altitude instead of falling or stopping abruptly.
- [ ] The Airplane stays cleanly inside visible sky margins clear of the top-left 0.8-second Home hold button and top-right 3-second **Parent Gate**.
- [ ] Fluffy clouds, floating golden stars, and glowing rainbow rings drift smoothly across the sky at toddler-friendly speed with steady respawn pacing; flying through a cloud puffs it apart with soft white puffs and a playful sound, while flying through stars or rainbow rings bursts them with rainbow sparkles and bright chimes.
- [ ] Collecting 5 stars or rainbow rings triggers a brief celebratory sky-sparkle burst with cheerful audio before play continues seamlessly without scores or menus.
- [ ] Tapping directly on the Airplane **Toy** triggers a joyful barrel roll / spin with a playful sparkle trail and sound.
- [ ] Raw pointer tracking keeps flight steering smooth even when a palm or second finger rests elsewhere on the screen.
- [ ] Entering **Wind-Down** transitions **Airplane Sky** to a starry night sky, clears/hides active collectible **Hotspots**, slows the Airplane into a gentle sleepy glide with closed eyes, and turns any tap into alternating gentle yawns/chimes with rising Zzzs; tapping "Wake Up" in **Parent Corner** (or starting a new calendar day) cleanly restores the daytime sky, awake Airplane, and drifting sky targets.
- [ ] Pure-Dart controller unit tests and end-to-end `PlayboxApp` flow tests cover steering, bounds clamping, sky target collisions, 5-collectible celebration, direct Airplane barrel roll, resting-palm tolerance, **Wind-Down** / **Wake Up**, and 0.8-second Home hold; `fvm flutter analyze` and `fvm flutter test` pass with zero issues.
