# Playbox

An ad-free, offline-first iPad play app for a 3-year-old built around open-ended themed Worlds, guided Activities, and gentle parent controls.

## Language

**World**:
A themed, landscape play environment (such as Fire Station, Dig Site, Airplane Sky, Ocean Reef, Slime Lab, Train Yard, or Bug Garden) presented as one or more fixed interactive scenes (the Fire Station has a town map and its Alarm scenes).
_Avoid_: Level, screen, mini-game.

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
Any animated figure that can have a Rive slot: the World Toys plus the Move & Go runner.
_Avoid_: Character, sprite, hero.

**Hotspot**:
An interactive target or prop in a World (such as a flame, dirt mound, block pad, drifting cloud, floating star, or rainbow ring) that triggers a visual and audio response when interacted with.
_Avoid_: Trigger, zone, button, prop.

**Load**:
One cycle of the Dump Truck's game in the Dig Site: a batch of boulders rolls in, the child breaks each one into the truck, and the full truck drives away.
_Avoid_: Round, wave, level.

**Alarm**:
One cycle of the Fire Truck's game in the Fire Station: the child taps a pin on the town map, the Fire Truck drives there, the fires are put out, and the map returns.
_Avoid_: Round, wave, level, mission.

**Pin**:
A marker on the Fire Station town map that starts an Alarm when the child taps it. Its size shows the Alarm's Severity.
_Avoid_: Button, marker, waypoint.

**Severity**:
How big an Alarm is: small, medium or big. Rolled once when a Pin appears; it sets the number of fires and whether one is a big fire.
_Avoid_: Difficulty, level, size class.

**Alarm scene**:
One of the three painted places (cottage, bakery, barn) where an Alarm's fires burn.
_Avoid_: Level, stage, room.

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

**Parade**:
The Train Yard celebration when every siding has been visited: the train runs a victory lap through all four sidings, then cars clear and animals refill.
_Avoid_: Round, win screen, level complete.

**Siding**:
One of the four places in the Train Yard (tunnel, station, bush, barn), joined to the main line by a spur and holding one waiting animal.
_Avoid_: Stop, spot, hiding spot.

**Spur**:
The branch track joining a siding to the main line; an open spur diverts the train into its siding, a closed one lets the train pass on the main line.
_Avoid_: Branch, siding track.

**Switch**:
The lever at a siding's junction that opens or closes its spur; it can be pulled only while the train is stopped, and its setting persists until pulled again, but a spur auto-closes as the train leaves its siding.
_Avoid_: Destination selector, button.

**Train Yard**:
A World in which the child pulls switches and drives the engine between sidings, with waiting animals boarding on arrival and cars following the engine.
_Avoid_: Level, train game, mini-game.

**Visit**:
A stop at a siding in the Train Yard; passing through a siding without stopping is not a visit.
_Avoid_: Pass-through, round.
