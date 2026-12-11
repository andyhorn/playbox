# Toddler story-loop patterns in no-fail play apps

Research for wayfinder ticket #40, under map #38 (Fire Station Rescue loop redesign).
Researched 2026-12-11.

## Question

How do well-regarded toddler apps (Sago Mini, Toca Boca, LEGO DUPLO and similar) pace a story loop with no fail state? Specifically:

1. How long does a 3-year-old stay with each beat?
2. Does the child steer or watch during travel?
3. How does the app show, without reading, that something needs help?
4. How does the app show that the job is done?

The aim is to shape the Fire Station Rescue loop: dispatch, journey, Rescue Site, and return.

## Short answer

- **Steer, but with forgiving control.** Every comparable travel loop found gives the child some input during the trip, so the drive is not a cut-scene. Sago Mini Road Trip lets the child control speed or drag the car [S4]. Jinja's Garden found that a character chasing the finger was too chaotic, so it switched to "draw a path, then release" [S1]. Research on 2-year-olds supports input that makes the child attend to the important thing on screen [R3]. Together with the observed play on map #38, where the child tried to drag the truck, this points to a **child-driven journey on a fixed road**: no steering off the road and no way to fail.
- **Beat length: there is no published per-beat number.** No source gives seconds per beat for toddler apps, so any per-beat figure below is a design estimate and is **unconfirmed**. Lab studies of 3-year-olds use 3- to 5-minute toy-play windows, and children are focused for about three quarters of that time [R1]. The whole Rescue should fit well inside that window, and each beat should be short enough that several Rescues fit in one sitting.
- **"Needs help" is a picture, not words.** Jinja's Garden uses a character with a **thought bubble that shows the wanted thing**. Engagement "skyrocketed" when children found one [S1]. Google's guidance is to combine sound and visuals, because children under 5 cannot read and may have the sound off [G1].
- **"Done" is a character's reaction plus a clear end.** Examples: a friend welcomes you on arrival and you take a vacation photo [S4][C1], and Jinja turns around and cheers [S5]. PBS KIDS designs "natural break points" that "announce success" [P1].

## Findings

### 1. No-fail framing in the reference studios

- The Sago Mini Road Trip letter to parents says: "no levels or time limits. It's pure play." [S4]
- Jason Krogh of Sago Sago: "We forego instructions, formal rules and assessment," and "We put the child in control of the experience." [S2]
- Toca Boca describes itself as making toys, not games, and says its apps are not designed for kids to compete and "win". These come from secondary interviews only [T1], so this is **unconfirmed against a first-party Toca source**.
- **Pure open-endedness was not enough for 3–6-year-olds.** Jinja's Garden was "initially designed … for purely open-ended play". In playtests, children "repeatedly ask[ed] their parents, 'What should I do?'". The team then "pivoted so nearly every character now starts with a request" and "added opening cinematics and intuitive in-world checklists" [S1]. This matches the map #38 observation that the child got bored without a purpose. It supports adding a Rescue loop on top of free play rather than replacing free play.
- Multi-day tests of Jinja's Garden found that children remembered open requests: "Days later, they would still vocalize, 'I still need to find X'." The children also "didn't get upset" when a request could not be met right away [S1]. A short wait before a Rescue starts is unlikely to frustrate the child. That is the designers' observation of their own playtests, not a controlled study.

### 2. Travel: steer or watch?

| App | What the child does during travel | Source |
|---|---|---|
| Sago Mini Road Trip | "Tap the right side of the screen to accelerate and tap the left side … to brake", or drag the car. There are two stops on the way (wash and refuel). | [S4] |
| Sago Mini Road Trip | The trip is "10 units long", and mile markers count down to arrival. The child cannot stop or change a trip once it has started. | [C1] (review, secondary) |
| Sago Mini Jinja's Garden | "Originally, she ran dynamically toward wherever a player held their finger … accidental touches sent Jinja lurching, creating major frustration." The team switched so that "holding the screen draws a dotted path … she doesn't run until the player lifts their finger." This "meant deliberately slowing down the game's overall pace." | [S1] |
| Sago Mini Friends | The trains "would otherwise drive off mid-story", so the team settled on "an inactivity timeout". | [S2] |
| LEGO DUPLO World | Release notes: "Build a train, and drive it through DUPLO World!", and for the ambulance: "driving through busy streets". The listing does not say whether the child steers, sets the speed, or watches. **Unconfirmed.** | [L1] |

Research on young children and screens:

- Kirkorian, Choi and Pempek (2016) studied 116 children aged 24–36 months. The youngest learned from touchscreen video "only when contingent video required specific" touches, meaning touches on the relevant spot, and not from just watching or touching anywhere [R3]. A later summary says the same contingency *disrupted* learning in 32–36-month-olds. That summary is secondary, and I did not read the original, so the age reversal is **unconfirmed** [R3]. This study measured word learning, not enjoyment, so it is indirect evidence for steering.
- Hirsh-Pasek et al. (2015) found that "enhancements" such as "hot spots, sounds, games, or short activities that grabbed children's attention … take away from, rather than enhance" the main activity [R2]. Their goal was learning, not play, so this applies loosely. Busy scenery during the journey, such as the #35 town as tappable hotspots, could pull the child away from the Rescue.

**Implications for the journey:**

1. **Let the child drive.** The map's evidence (the child dragged the truck) matches Road Trip's speed-control and drag model [S4]. A pure cut-scene drive would be the only travel beat among the references with no child input.
2. **Use a fixed route with forgiving input.** Jinja's Garden shows that free, finger-chasing movement fails with preschoolers [S1]. Keep the truck on the road and let input set only *go* and *how fast*, or let the child drag the truck *along* the road. Then a wrong touch cannot send the truck anywhere bad.
3. **Make the progress toward arrival visible**, like Road Trip's countdown markers [C1]. A 3-year-old cannot count to 10 reliably, so the marker should be a picture, such as the Rescue Site growing closer on the horizon. This is a design inference and is **unconfirmed**.
4. **Decide what happens when the child stops.** Sago chose an inactivity timeout for Friends [S2]. Two options for the playtest:
   - The truck waits, sirens on, until the child drives again.
   - The truck creeps forward slowly after a few seconds of no input.
5. **Let the child end a Rescue early.** Reviewers criticised Road Trip because a trip could not be stopped [C1]. Wind-Down and Quiet Mode already need an exit path, so a Rescue should be able to end without being finished.

### 3. Beat length for a 3-year-old

What the evidence supports:

- **Acar et al. (2018)** ran a toy-play task of "up to five minutes". The mean proportion of time children were focused was .64 at 30 months, **.76 at 36 months**, and .83 at 42 months [R1]. At 3 years, a child stays on one toy for most of a few-minute window, but not all of it.
- **Ruff and Lawson (1990)**, and **Ruff and Capozzoli (2003)**, as cited by Acar et al.: focused attention lasts longer with age, and "older children could focus their attention significantly longer than younger children." [R1] I could not reach either original.
- **Attention in one context does not predict attention in another.** Researchers who measured toddlers across several play situations found "generally low or non-significant cross-context correlations" [R4]. This quote is from a search summary that names two different authors for it, so the attribution is **unconfirmed**. If it holds, every beat therefore has to earn the child's attention on its own.
- A figure of "2 to 8 min" of sustained attention at this age, credited to Ruff and Capozzoli (2003), appears only in a secondary summary of a 2025 paper [R5]. I could not reach the paper. **Unconfirmed; do not rely on it.**
- **Gaps.** No source found gives seconds per beat for a toddler app. Jinja's Garden's only timing detail is "water the plant and seconds later it's fully grown" [S1]. PBS KIDS recommends "natural break points" but gives no lengths [P1].

**Recommended starting budget (unconfirmed estimate for the side-by-side playtest):**

| Beat | Start at | Reasoning |
|---|---|---|
| Dispatch (alarm, the child taps the truck or the bell) | about 3–5 s | One clear cue and one tap. In Jinja's Garden the request comes first and the action follows at once [S1]. |
| Journey (the child drives) | about 10–20 s | Long enough to feel like a trip but short next to a few-minute attention window [R1]. Road Trip breaks its trip into countable chunks with stops [S4][C1]. |
| Rescue Site (spray or ladder) | as long as the child keeps acting; the job finishes after a fixed amount of spraying, not a timer | No-fail: the Rescue always completes. Feedback follows each action [G1]. |
| Return and celebrate | about 5–10 s, optionally skippable | A short end that announces success, then a natural break point [P1]. |

The full loop would be about 1–2 minutes, which leaves room inside one focused window for a second Rescue. Tune these numbers by watching the child; they are not measurements.

### 4. Showing that something needs help, without reading

- **Thought bubble with a picture of the need.** "The moment they stumbled across a character with a thought bubble, their engagement skyrocketed." [S1] For the Fire Station, this could be a cat in a tree with a bubble showing the ladder, or smoke rising from a building.
- **Combine sound and visuals.** Children under 5 "can't read and may not know how to turn the sound on if it's off", so use "a combination of sound, visuals, and text" [G1]. For a non-reader, that means an alarm sound **and** a visual cue (flashing station light, smoke) that still works with Quiet Mode or the sound muted.
- **Use visual hints, not error text.** Point the child to the next step with "strong visual hints like arrows, highlights, or pulses" [G1]. The existing Hotspot pulse fits this.
- **No dialogue at all is a valid choice.** Jinja's Garden's interactions "are designed with no spoken or written words" [S1].
- **Opening cinematics** introduce the goal [S1]. A short dispatch animation (bell rings, then the doors open) plays that role in the Rescue loop.

### 5. Showing that the job is done

- **A character reacts.** Road Trip ends with "A warm welcome awaits you from your friend!" [S4], followed by a vacation photo [C1]. In Doodlecast, Jinja "turns around and cheers" so that kids feel they are "not just … talking to themselves" [S5].
- **Feedback is immediate and positive.** Use "rewarding visuals, animation, and sound" when a task is finished [G1]. Give "positive audio and visual feedback, and allow the kid to get back into the experience quickly" [G1].
- **The Rescue ends at a clear break point.** PBS KIDS builds in "natural break points" such as "breaks to announce success" and avoids designs meant to keep children playing for long periods [P1]. This fits Wind-Down: the return to the station is a natural place to stop.
- **Avoid prizes and progression.** Jinja's Garden has children "claim their prize" [S1], but map #38 rules out progression and unlocks. A thank-you from the rescued character, such as the cat hopping into the truck, gives the reward without a collection mechanic.

## Decisions this informs

1. **Steering during travel:** steer, on a fixed road. Candidate styles to build side by side:
   - (a) drag the truck along the road;
   - (b) hold to drive, release to stop;
   - (c) tap the left and right sides for speed, Road Trip style.

   A pure cut-scene drive is the control condition.
2. **Inactivity during the drive:** choose between wait-with-sirens and slow auto-creep. Sago used a timeout [S2].
3. **"Needs help" signal:** a thought bubble or picture cue at the Rescue Site, plus an alarm that does not depend on sound.
4. **"Done" signal:** the rescued character reacts and thanks the child, the truck returns, then a natural break point. No collectibles.
5. **Beat budget:** start from the table above and tune it in playtests. The per-beat numbers are unconfirmed.

## Not verified / gaps

- Per-beat durations for any toddler app: no first-party source found.
- The steering mechanics of LEGO DUPLO World's train and ambulance drives: the listing does not say.
- A first-party Toca Boca design write-up: only secondary interviews found.
- The original texts of Ruff and Lawson (1990), Ruff and Capozzoli (2003), and the full Kirkorian, Choi and Pempek (2016) paper: all were paywalled or blocked (core.ac.uk returned HTTP 403).
- A Disney Research paper on interactive preschool TV appeared in search results with a "pause for two seconds" convention, but the PDF could not be read here. **Unconfirmed; not used.**

## Sources

First-party, studio and platform:

- **[S1]** Apple Developer, "ADA Q&A: Seeding imagination in Sago Mini Jinja's Garden" (Ben Stirling, Jason Krogh, Danielle Rainey). https://developer.apple.com/news/?id=3t6o5jec
- **[S2]** Joan Ganz Cooney Center, "Q&A with Sago Sago's Jason Krogh" (2014). https://joanganzcooneycenter.org/2014/11/14/qa-with-sago-sagos-jason-krogh/
- **[S4]** Sago Mini, "Road Trip letter to parents". https://sagomini.com/article/road-trip-letter-to-parents/
- **[S5]** Joan Ganz Cooney Center, "Podcast Transcript: The App Fairy Talks to Sago Mini" (2018). https://joanganzcooneycenter.org/2018/01/11/podcast-transcript-the-app-fairy-talks-to-sago-mini/
- **[L1]** App Store, "LEGO DUPLO World" (StoryToys Limited). https://apps.apple.com/us/app/-/id1458749093
- **[G1]** Google for Developers, "Designing engaging apps" (Building for Kids). https://developers.google.com/building-for-kids/designing-engaging-apps
- **[P1]** ZERO TO THREE, "Getting the Most Out of Screen Time: The PBS KIDS Approach to Learning Through Media". https://www.zerotothree.org/resource/journal/getting-the-most-out-of-screen-time-the-pbs-kids-approach-to-learning-through-media/

Research:

- **[R1]** Acar, Frohn, Prokasky, Molfese and Bates (2018), "Examining the Associations Between Performance Based and Ratings of Focused Attention in Toddlers", *Infant and Child Development* 28(1), e2116. https://pmc.ncbi.nlm.nih.gov/articles/PMC6402356
- **[R2]** Hirsh-Pasek et al. (2015), "Putting Education in 'Educational' Apps", *Psychological Science in the Public Interest* 16(1). Authors' Q&A: https://www.psychologicalscience.org/publications/observer/obsonline/qa-with-pspi-authors.html
- **[R3]** Kirkorian, Choi and Pempek (2016), "Toddlers' word learning from contingent and noncontingent video on touch screens", *Child Development* 87, 405–413. https://doi.org/10.1111/cdev.12508. Abstract fragments were read through search results; I did not read the full text.
- **[R4]** Gaertner, Spinrad and Eisenberg (2008), "Focused Attention in Toddlers: Measurement, Stability, and Relations to Negative Emotion and Parenting", *Infant and Child Development* 17(4). https://pmc.ncbi.nlm.nih.gov/articles/PMC2607062. Search results attributed the cross-context correlation quote to a review, and I did not confirm it in this paper's text. **Unconfirmed attribution.**
- **[R5]** A 2025 *Early Childhood Education Journal* article, seen only through a search summary because the publisher's site redirected to a login. https://link.springer.com/article/10.1007/s10643-025-01985-w

Secondary:

- **[C1]** Common Sense Media, "Sago Mini Road Trip" review. https://www.commonsensemedia.org/app-reviews/sago-mini-road-trip
- **[T1]** PocketGamer.biz, "Child's play: How Toca Boca is leading the kid app revolution". https://www.pocketgamer.biz/childs-play-how-toca-boca-is-leading-the-kid-app-revolution/. I saw this only through a search summary and did not fetch it.
