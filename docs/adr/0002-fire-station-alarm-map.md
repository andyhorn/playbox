# Fire Station is a town map of Alarms, drawn edge to edge

Status: accepted

The 2026-12-09 Fire Station brainstorm decided on "one busy fixed screen, no panning": every World is a fixed 1366×1024 canvas, letterboxed on wider iPads, and drag is the spray gesture so it cannot also pan. The Fire Station no longer follows that. It opens on a painted town map with Alarm pins, the Fire Truck drives to the pin the child taps, the Alarm plays in one of three painted scenes (cottage, bakery, barn), and the map returns after a send-off. The map and each scene are still fixed screens with no panning, so the reasons given for "no panning" still hold. What changed is that the World has several screens, and the Fire Station draws them with its own camera that scales the stage until it covers the whole iPad screen, cropping a little off the top and bottom instead of leaving letterbox strips. Every other World and Activity keeps the shared fixed, letterboxed camera.

*Update (PR #64):* The Dig Site Dump Truck Load game (`DigSiteGame`) also uses the shared `CoverStageCamera` so the Slate & Timber quarry backdrop fills wide iPads edge to edge. All remaining Worlds and Activities still use the fixed, letterboxed camera.

We chose this because the child tired of the single pop-up-fire screen, and the games the child plays elsewhere pick the next game from a map screen. The state of the map and the Alarm loop lives in pure-Dart controllers (`FireMapFlow`, `FireAlarmController`) and Flame only renders them, as ADR 0001 requires. Reversing it later means painting a new single-screen Fire Station and dropping the cover camera, and the painted map, scene and pin art would go unused. The Fire Station's art, sounds and map layout were built before the child had played the prototype, so whether the child enjoys it is still unconfirmed.

During Wind-Down the map dims and its pins clear, as the old fires did. The spec proposed this and it is now the behaviour.
