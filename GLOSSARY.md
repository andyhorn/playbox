# Playbox

An ad-free, offline-first iPad play app for a 3-year-old built around open-ended themed Worlds, guided Activities, and gentle parent controls.

## Language

**World**:
A themed, landscape play environment (such as Fire Station, Dig Site, or Airplane Sky) presented as a single interactive scene.
_Avoid_: Level, map, screen, mini-game.

**Activity**:
A guided, prompt-and-response play experience (such as Shape Sorter, Move & Go, or early-learning Find and Count play) paired with gentle feedback alongside open-ended Worlds.
_Avoid_: Mini-game, quiz, level, test, drill.

**Prompt**:
A single spoken or visual cue inside an Activity (such as a direction in Move & Go or a shape board in Shape Sorter) paired with the interactive stage elements needed to complete it.
_Avoid_: Question, challenge, card, round.

**Choice Tile**:
An oversized interactive symbol tile presented during a Find Activity (displaying a pure letter glyph or numeral) that the child taps to answer a Prompt.
_Avoid_: Answer button, card, option, flashcard.

**Drop Zone**:
The oversized target container in Count Play (such as a dump truck bed or basket) that receives dragged Playbox props and increments the live numeral count.
_Avoid_: Bucket, bin, slot, hitbox.

**Toy**:
A primary interactive object inside a World (such as a fire truck, excavator, dump truck, crane, or airplane) that responds to touch and triggers reactions.
_Avoid_: Sprite, entity, widget, character.

**Actor**:
Any animated figure that can have a Rive slot: the World Toys, the Rescuees and the Move & Go runner.
_Avoid_: Character, sprite, hero.

**Hotspot**:
An interactive target or prop in a World (such as a flame, dirt mound, block pad, drifting cloud, floating star, or rainbow ring) that triggers a visual and audio response when interacted with. A Hotspot may be stationary or moving (such as a passing car or a drifting cloud).
_Avoid_: Trigger, zone, button, prop, ambient mover.

**Job**:
A sequence in which a Toy travels to a target in its World and does something there (such as a fire truck raising its ladder at a tree, or an excavator digging at a pile).
_Avoid_: Task, quest, mission.

**Rescue**:
A Job in the Fire Station World in which the fire truck is dispatched from the station, travels to a Rescue Site, helps something in trouble there (such as a cat stuck in a tree or a fire), and returns to the station. A Rescue always completes, with no fail state.
_Avoid_: Mission, emergency, level, callout.

**Dispatch**:
The start of a Rescue: the station alarm rings and shows a picture of what needs help, then the child sends the fire truck out.
_Avoid_: Callout, alert, launch.

**Road Stop**:
A Hotspot on the road during a Rescue that blocks the fire truck on its way to the Rescue Site until the child taps it (such as a car in the way, a red light, or a dog). A Road Stop never clears by itself.
_Avoid_: Obstacle, checkpoint, gate, roadblock.

**Rescue Site**:
The place a Rescue travels to, where the child does the helping (such as spraying water or raising the ladder).
_Avoid_: Scene, level, emergency, location.

**Station Time**:
The calm play at the fire station between Rescues, before the next Dispatch.
_Avoid_: Idle, lull, quiet stretch, downtime.

**Rescuee**:
The Actor a Rescue saves (such as the bear cub at the house fire or the kitten in the tree). It waits at the Rescue Site, cheers once helped, rides home in the fire truck, and waves goodbye and walks home at the station.
_Avoid_: Character, victim, pet, passenger.

**Need bubble**:
The picture bubble that shows, without words, what needs help on a Rescue. It appears over the station at Dispatch and again over the Rescue Site, and it pops when the job there is done.
_Avoid_: Speech bubble, hint, prompt, icon.

**Home Hub**:
The icon-only launch gallery displaying available Worlds and Activities so a non-reading child can enter any destination with one tap.
_Avoid_: Main menu, dashboard, launcher.

**Parent Corner**:
The parent-only settings overlay for audio, session, and Activity preferences (such as Master Volume, Quiet Mode, Wind-Down Timer, and letter/number options).
_Avoid_: Admin panel, settings modal.

**Parent Gate**:
The 3-second continuous press-and-hold gesture required to open the Parent Corner and prevent accidental child access.
_Avoid_: Lock screen, pin gate.

**Quiet Mode**:
An app-wide calm audio profile that mutes loud alerts and intense effects (such as sirens), softens remaining sound effects and Activity spoken prompts, and tones down celebratory sparkles and idle voice nudges.
_Avoid_: Mute, silent mode.

**Wind-Down**:
The timed end-of-session state in which the Home Hub dims to a calm evening palette, active Worlds dim to night with sleeping Toys, and active Activities finish the current prompt before dimming to night with paused prompts, instead of abruptly locking the app.
_Avoid_: Lockout, timeout, screen block.

**Nightness**:
The 0-1 eased value by which a World's or Activity's visuals have dimmed into Wind-Down; 0 is day, 1 is full night. Components such as `NightSkyComponent` may take it through a general-purpose parameter, for example `opacity`.
_Avoid_: dim level, fade value.
