# Right and wrong feedback design for a 3-year-old

Type: grilling
Status: resolved

## Question

Playbox v1 enforces zero fail states and zero error buzzers, while v2 **Activities** introduce right/wrong feedback for a 3-year-old. What exact visual, audio, and flow behavior should happen on:
1. A **correct** response (celebration intensity, transition timing to next prompt)?
2. A **first wrong** response (gentle redirection such as naming what was tapped, friendly wobble/soft sound, or explicit try-again cue)?
3. **Repeated wrong** responses (progressive visual hinting/spotlight, auto-assist after N misses, or unlimited retries)?

How do we make right/wrong feedback unmistakable for a 3-year-old without causing frustration or breaking Playbox's calm identity?

## Answer

### Sensory invariants
- Zero error buzzers, zero red X icons, zero corrective or negative wording ("wrong", "no", "almost"), and zero timers, scores, or streak counters. (**Quiet Mode** and **Wind-Down** overrides are governed separately by [Quiet Mode and Wind-Down behavior inside Activities](./05-quiet-mode-and-wind-down-in-activities.md).)

### Correct response
- **Visual & audio celebration (warm & calm):** Target pops/bounces with a soft golden glow and brief sparkle burst (plus the anchor-icon reveal for letters per [Age-3 letters and numbers pedagogy and content scope](./02-pedagogy-and-content-scope.md)), accompanied by a warm ascending chime and the full spoken reinforcement (e.g., `"B! B says /b/ — Bus!"` or number confirmation).
- **Transition timing & celebration lock:** Stage inputs lock for the duration of the celebration so eager taps cannot misfire on the incoming prompt, then the **Activity** auto-advances **~0.8–1.0s** after the reinforcement voice finishes.

### First wrong response
- **Audio & voice:** Plays a soft woodblock/marimba *plunk* followed by a calm repeat of the target prompt only (e.g., `"Find B!"`), with no corrective phrasing and without naming the wrong tile.
- **Visual:** The tapped tile performs a gentle horizontal wobble and then returns to normal full brightness (keeping all choices equal until repeated-miss hinting activates).

### Repeated wrong responses (progressive visual spotlight)
- **Miss 2:** Plays the same soft plunk, gentle wobble, and calm prompt repeat, and adds a **gentle warm glow/pulse on the correct tile**.
- **Miss 3+:** Softly **dims the wrong tiles** while keeping the correct tile bright with its gentle glow/pulse until the child taps it.
- **Child always finishes:** Prompts never auto-skip or lock out — the child always taps the correct target and earns the warm celebration themselves.

### Idle / no-response nudges
- After **~6–8s** with no tap: one gentle spoken repeat of the prompt.
- After another **~6–8s** with no tap: one subtle visual pulse on the target (or on an uncounted object during 1-to-1 counting).
- Thereafter: wait quietly without looping or nagging. (Manual prompt replay ergonomics will be pinned down alongside the concrete **Activity** lineup.)

### Rapid tapping, palm bounces & voice cutover
- **Bounce debounce (~350ms):** Ignore accidental micro-bounces within ~350ms so a double-bounce or palm brush does not count as an extra miss.
- **Deliberate taps & voice interruption:** Deliberate taps on another tile during an active prompt are accepted immediately (never locking out quick self-correction), using single-channel interruptible voice so the newest clip cuts over cleanly with zero audio overlap.

### 1-to-1 object counting feedback
- Every uncounted object is a valid next tap: tapping one plays a soft chime + spoken number, increments the live written numeral (`1, 2, 3...`), and marks the object as counted; reaching the target count triggers the warm celebration and ~0.8–1.0s post-voice auto-advance.
- Tapping an **already-counted** object produces a gentle tactile bounce and soft pop without incrementing the count or triggering wrong-tap feedback.
- Any numeral-selection step inside a counting **Activity** uses the standard choice-tile right/wrong rules above.

### Downstream impact
- Unblocks [Concrete v2 Activity lineup and interaction loops](./07-v2-activity-lineup-and-core-loops.md) (`01`, `02`, and `03` are all now resolved).
- Keeps voice-clip scope lean in [Spoken voice sourcing and Parent Voice Recorder decision](./06-voice-sourcing-and-parent-voice.md) (no `"That's <X>"`, `"Almost!"`, or `"Here is <X>"` corrective frames needed; requires single-channel voice cutover plus soft ascending chime, woodblock/marimba plunk, and counting pop SFX).

## Comments

- **2026-12-06 (Update from resolved lineup):** [Concrete v2 Activity lineup and interaction loops](./07-v2-activity-lineup-and-core-loops.md) specifies **Count Play** as pure drag into an oversized **Drop Zone** (dump truck bed / basket): counting increments trigger on **drop into the Drop Zone** (with generous magnetic snap and gentle spring-back on partial drops); tapping an uncounted prop plays a playful directional wiggle/bounce hint toward the **Drop Zone** without counting or playing an error sound; tapping an already-counted prop inside the **Drop Zone** keeps the soft bounce + pop with no increment.
