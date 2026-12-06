# 02: Parent Gate, Parent Corner, Quiet Mode, and Wind-Down persistence

**What to build:** Protect a **Parent Corner** overlay behind a 3-second continuous press-and-hold **Parent Gate** on a subtle top-right gear icon. Inside the **Parent Corner**, parents can adjust **Master Volume**, toggle **Quiet Mode** (suppressing loud alerts while keeping soft pops/chimes), and start a **Wind-Down** timer (presets plus immediate sleep) or tap "Wake Up". When **Wind-Down** activates, the active **World** dims to a starry night palette and **Toys** enter a sleepy state instead of locking the screen. Persist **Master Volume**, **Quiet Mode**, and **Wind-Down** locally across restarts, clearing **Wind-Down** only when a parent taps "Wake Up" or a new calendar day begins.

**Blocked by:** 01: Landscape shell, Home Hub, and Flame World foundation

**Status:** ready-for-agent

- [ ] Holding the **Parent Gate** gear icon continuously for 3.0 seconds opens the **Parent Corner**; releasing early resets progress without opening it.
- [ ] **Parent Corner** exposes **Master Volume** control, **Quiet Mode** toggle, **Wind-Down** timer presets + immediate activation, and a "Wake Up" action when **Wind-Down** is active.
- [ ] Audio routing scales playback by **Master Volume** and suppresses `loud_alert` sounds when **Quiet Mode** is enabled.
- [ ] When the **Wind-Down** timer expires (or is triggered immediately), the **World** dims to night with stars, puts **Toys** to sleep, and maps interactions to soft yawns/chimes.
- [ ] **Master Volume**, **Quiet Mode**, and **Wind-Down** state persist locally across app restarts, and **Wind-Down** clears automatically when the calendar date changes.
- [ ] Unit and widget tests verify **Parent Gate** timing, **Quiet Mode** audio filtering, **Wind-Down** countdown/persistence/new-day reset, and **Parent Corner** controls.
