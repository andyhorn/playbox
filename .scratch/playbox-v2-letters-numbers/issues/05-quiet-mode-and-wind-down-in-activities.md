# Quiet Mode and Wind-Down behavior inside Activities

Type: grilling
Status: resolved

## Question

Guided **Activities** depend on spoken prompts for a non-reading 3-year-old, whereas Playbox's **Quiet Mode** suppresses loud alerts and **Wind-Down** dims **Worlds** to sleep.

1. Under **Quiet Mode**, should spoken voice prompts stay audible at a calm level while celebratory SFX are softened/muted, or should **Quiet Mode** also silence voice prompts (and if so, how does a non-reading child know what to do)?
2. Under **Wind-Down**, how should an active **Activity** transition to sleep (for example, finishing the current prompt then showing a sleepy goodnight screen, or dimming immediately and pausing prompts until Wake Up / next calendar day)?

## Answer

### 1. Quiet Mode (App-Wide Calm Profile + Activity Behavior)
- **App-wide calm audio attenuation:** **Quiet Mode** remains an audio-softening profile (never mute) applied consistently across both **Worlds** and **Activities**. It continues to suppress `loudAlert` sounds (such as sirens in **Worlds**) and applies a **~65% calm volume multiplier** (layered on top of **Master Volume**) to all remaining audio—both `standard` **World**/**Activity** SFX and **Activity** spoken prompts/reinforcements.
- **Spoken prompts stay usable:** Because a non-reading 3-year-old depends on spoken cues, **Activity** prompts, tap feedback, reinforcements, and explicit prompt replays remain audible at the softened ~65% level.
- **Toned-down celebration visuals:** Celebratory sparkles and glows on correct answers are visually toned down (softer glow, fewer/gentler particles) while **Quiet Mode** is enabled.
- **Visual-only idle nudges:** Under **Quiet Mode**, skip the ~6–8s spoken idle repeat from [Right and wrong feedback design for a 3-year-old](./03-right-wrong-feedback-for-age-3.md) and show only the subtle visual pulse after idle, keeping audio strictly tied to active prompts and child taps.
- **Live application:** Toggling **Quiet Mode** in **Parent Corner** takes effect immediately on audio routing and visuals without restarting the **Activity**.

### 2. Wind-Down Inside Activities
- **Transition timing on scheduled timer expiry (graceful finish):** When a scheduled **Wind-Down** countdown expires mid-**Activity**, let the child finish the single prompt currently on screen (including its celebration) without starting a next prompt, then transition smoothly into the sleepy night stage. If the child is inactive for **~15 seconds** after timer expiry (inactivity timer resets on active taps, e.g., during 1-to-1 counting), transition to sleep automatically.
- **Transition timing on manual "Wind Down Now":** When the parent triggers **Wind-Down** immediately from **Parent Corner**, the **Activity** enters the sleeping night stage immediately (no grace prompt; it is already asleep when **Parent Corner** closes).
- **Home Hub return during grace window:** Because `windDownActive` is already persisted true upon expiry, exiting to **Home Hub** during a grace prompt transitions directly into sleeping entry behavior for all **Worlds** and **Activities**.
- **Sleeping Activity stage (matches Worlds):**
  - Dim the **Activity** stage to a starry night sky and rest tiles/props quietly.
  - Cancel and pause all spoken prompts, reinforcements, and idle nudges (zero spoken voice at bedtime; no extra "Goodnight" voice clip required).
  - Tapping anywhere on the sleeping **Activity** stage plays alternating soft `windDownYawn` / `windDownChime` cues and emits floating `sleepyZzz` particles, matching `WorldController`.
  - Entering an **Activity** from **Home Hub** while **Wind-Down** is active plays `windDownChime` (instead of the **Activity** entry chime and first spoken prompt) and opens straight into the sleeping night stage.
- **Persistence & Wake-Up behavior:**
  - Persists locally across app restarts via `ParentSettingsController` (`windDownActive`, `windDownTriggeredDateIso`) until manual **Wake Up** in **Parent Corner** or a new calendar day.
  - When **Wake Up** triggers while a sleeping **Activity** stage is open, brighten smoothly back to daytime, clear any pre-sleep partial counts or miss counters, play the gentle **Activity** entry chime, and start a fresh prompt cleanly.

### 3. Domain & Cross-Ticket Impact
- Updated **Quiet Mode** and **Wind-Down** definitions in `GLOSSARY.md` to encompass both **Worlds** and **Activities**.
- Logged app-wide ~65% **Quiet Mode** attenuation (and zero extra **Wind-Down** voice clip) in [Spoken voice sourcing and Parent Voice Recorder decision](./06-voice-sourcing-and-parent-voice.md) for `AudioPort` / `RoutedAudioPort` design.
- No ADR needed (tunable behavioral profile, not an irreversible architectural lock).

## Comments

- **2026-12-06 (Cross-ref from `08`):** Per [Home Hub navigation for Worlds and Activities](./08-home-hub-navigation-for-worlds-and-activities.md), `HomeHubView` also gently dims to a calm starry evening palette (with subtle moon accent) while `windDownActive` is true, keeping all 5 cards tappable straight into their sleeping night stages.
