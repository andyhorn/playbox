# Art prompts: Worlds rollout (ticket 04)

One image prompt for each image that 04a part 3, 04b and 04c need. Each prompt block below is complete on its own. The art tool is the Antigravity `agy` CLI (user decision, 2026-12-09); Gemini by hand is the fallback.

## How to use this file

1. Claude runs one prompt block with `agy -p` in an isolated scratch folder, verbatim, asking for the **Aspect ratio** given. Where an entry says to upload an image, Claude copies that image into the folder and tells `agy` to pass it to the image tool as the input image. Claude doesn't use `--dangerously-skip-permissions`.
2. Claude checks the output's size and aspect ratio, and saves it under the exact file name given in `.scratch/playbox-phase-3-polish/pilot/`, with the raw output beside it. `agy` returns a JPEG (1152×864 for 4:3 on 2026-12-09), so check a sprite's background for JPEG noise before the flood-fill.
3. Claude processes it into `.scratch/playbox-phase-3-polish/pilot/processed/` with the command given, and shows it to you.
4. Only after you approve it does Claude copy it into `assets/images/`, under the same name. A sprite that replaces an existing one keeps its file name, so the code that loads it doesn't change.

Every processing command runs from the repo root and needs ImageMagick 7 (`/opt/homebrew/bin/magick`). Run `mkdir -p .scratch/playbox-phase-3-polish/pilot/processed` once first: the `python3` commands create that folder, but the `magick`-only commands don't. The three custom commands, for the clouds, the ribbon and the hills, were run on synthetic test images on 2026-12-09: each exited 0, the background came out transparent, and the subject stayed opaque. Since then only the clouds' `-resize` limits have changed. Check the edge pixels of the first real cloud for a thin green rim, because this command skips the alpha softening that the `sprite` mode applies.

### Rules every prompt follows, and why

- **Day look only.** The game darkens each picture for Wind-Down itself, so no image is painted at night.
- **Sprites on a flat, plain background with a generous margin, and no ground shadow.** The processing step removes the background with a flood-fill from the edges. A shadow, a ground line or paper texture in the background survives that fill and shows as a smudge.
- **A closed outline around every shape.** The flood-fill stops at the outline. A white area with no outline that touches the background would be erased.
- **Drawn proportions match the box the game draws the sprite in.** The game stretches each sprite into a fixed box today. 04b changes that, but art drawn at the box's proportions looks right either way.
- **Vehicles face right.** The game mirrors them when they drive left.

### Shared style

Every prompt below except the clean plate includes this paragraph. The clean plate is an edit of the approved painting, so its prompt asks the image tool to match that painting instead of restyling it. The paragraph matches the approved `pilot/fire_station_backdrop.png` and `pilot/fire_truck.png`.

> Warm Picture-Book style: a hand-painted gouache children's picture-book illustration with soft, visible brush texture. Gentle hand-drawn outlines in warm dark brown (never black), of even medium weight. A muted, warm palette: brick red, mustard yellow, sage green, soft sky blue, cream and warm tan. Rounded, chunky, toy-like shapes with simple forms and no fine detail. Soft, even daylight with a light highlight from the top left, and no hard shadows. No text, no letters, no numbers, no logos, and no faces. Calm and friendly for a three-year-old.

---

## 04a part 3: Fire Station

### `fire_station_backdrop_plate.png` (clean plate)

- **What it is:** the approved Fire Station backdrop with the tree and the four clouds removed. Part 3 cuts the tree and clouds from the original painting and lays them over this plate so they can sway. Only the areas where the tree and clouds were are taken from this image. Everything else stays the original art.
- **How:** pass `assets/images/fire_station_backdrop.png` (1366×1024) to the image tool as the input image, with the prompt below.
- **Generated:** 2026-12-09 with `agy` on the first try (1152×864 JPEG output, exactly 4:3, upscaled to 1366×1024). Saved as `pilot/fire_station_backdrop_plate.png`, with the raw output as `pilot/fire_station_backdrop_plate_raw.jpg`. Registration is checked in part 3.
- **Aspect ratio:** 4:3, the same as the upload.
- **Processing:** none. Don't crop or resize it. Part 3's registration check (`docs/plan/2026-12-09-feat-worlds-rollout-foundation-part-3-plan.md`, step 3b) measures whether anything moved, and records the result in this file. If the check fails, try once more, or stop: sway then moves to 04b.

```text
Edit this exact image. Remove the big leafy tree on the right side and the four small white clouds in the sky. Paint in what was behind them so it looks as if they were never there: continue the sky's soft blue-to-cream gradient where the clouds were, and continue the green hills and the low round bushes along the hill line where the tree stood, with the sandy ground running straight across underneath. Match the existing gouache brush texture and colours exactly. Do not move, resize, recolour or redraw anything else: the red firehouse, its roof and door, the hills, the bushes on the left, the ground and the sky must stay exactly where they are, pixel for pixel. Keep the same 4:3 framing and the same size, 1366 by 1024. No new objects, no text.
```

---

## 04b: Dig Site

Stage layout (1366×1024): the ground band starts at y ≈ 717, 30% of the height up from the bottom (`worldStageGroundHeightRatio`). The vehicles, dirt mounds and block stack are drawn by the game in the yard at y ≈ 700-850. So the backdrop's yard must stay empty.

### `dig_site_backdrop.png` (clean plate)

- **Size:** 1366×1024, opaque. **Aspect ratio:** 4:3.
- **No tree and no clouds.** Those are separate sprites (below), so that they can sway.
- **Processing:** `python3 tool/process_storybook_assets.py backdrop .scratch/playbox-phase-3-polish/pilot/dig_site_backdrop.png .scratch/playbox-phase-3-polish/pilot/processed/dig_site_backdrop.png --width 1366 --height 1024`

```text
A wide landscape background for a children's construction-site play scene, 4:3, 1366 by 1024 pixels, straight-on side view with a flat horizon. The bottom 30 percent is a wide, flat, empty yard of packed warm tan and ochre dirt with a few faint tyre tracks, completely clear of objects. Behind the yard, along the horizon, soft rolling quarry hills in sage green and warm sandy brown with a few rounded stepped cuts in the nearest hill. On the far left of the horizon stands one small plain wooden signpost with a blank sign, and on the right a short, low wooden construction fence with three posts; both are small and sit on the horizon line, not in the yard. The top 55 percent is open sky only, a soft gradient from gentle sky blue at the top to warm cream near the hills: no clouds, no sun, no birds, no trees anywhere in the picture. Warm Picture-Book style: a hand-painted gouache children's picture-book illustration with soft, visible brush texture. Gentle hand-drawn outlines in warm dark brown (never black), of even medium weight. A muted, warm palette: brick red, mustard yellow, sage green, soft sky blue, cream and warm tan. Rounded, chunky, toy-like shapes with simple forms and no fine detail. Soft, even daylight with a light highlight from the top left, and no hard shadows. No text, no letters, no numbers, no logos, and no faces. Calm and friendly for a three-year-old.
```

### `dig_site_tree.png`

- **Drawn at:** about 300×400 in the stage. This is a proposal; 04b fixes the final size when it wires the sway layer.
- **Aspect ratio:** 3:4.
- **Processing:** `python3 tool/process_storybook_assets.py sprite .scratch/playbox-phase-3-polish/pilot/dig_site_tree.png .scratch/playbox-phase-3-polish/pilot/processed/dig_site_tree.png --width 600 --height 800`

```text
A single friendly leafy tree for a children's picture book, side view, standing upright: a rounded, cloud-like canopy of soft sage and olive green leaf clumps on a short, sturdy warm-brown trunk with a slightly flared base that ends in a flat, straight bottom edge. The tree is about three quarters as wide as it is tall. Centre it on a plain, flat, pure white background with a wide empty white margin on every side. No ground, no grass, no shadow, no other objects. Every shape is closed by its outline. Warm Picture-Book style: a hand-painted gouache children's picture-book illustration with soft, visible brush texture. Gentle hand-drawn outlines in warm dark brown (never black), of even medium weight. A muted, warm palette: brick red, mustard yellow, sage green, soft sky blue, cream and warm tan. Rounded, chunky, toy-like shapes with simple forms and no fine detail. Soft, even daylight with a light highlight from the top left, and no hard shadows. No text, no letters, no numbers, no logos, and no faces. Calm and friendly for a three-year-old.
```

### `dig_site_cloud_1.png`

- **Drawn at:** about 260×120 in the stage. This is a proposal; 04b fixes the final size.
- **Aspect ratio:** 16:9.
- **Background:** flat green, not white. A white cloud on a white background would be erased with it.
- **Processing** (a custom command, because the background is green):
  `magick .scratch/playbox-phase-3-polish/pilot/dig_site_cloud_1.png -alpha set -fuzz 15% -fill none -draw "color 0,0 floodfill" -trim +repage -bordercolor none -border 16x16 -resize '520x240>' -strip PNG32:.scratch/playbox-phase-3-polish/pilot/processed/dig_site_cloud_1.png`

```text
A single soft, puffy cartoon cloud for a children's picture book: a wide, low cloud made of four or five rounded bumps with a flat-ish bottom, about twice as wide as it is tall. Cream-white body with a gentle pale blue-grey shading along its underside and a soft, light warm-brown outline all the way round. Centre it on a perfectly flat, even, solid bright green background (#00B140) with no texture and no gradient, with a wide empty green margin on every side. Nothing else in the picture. Warm Picture-Book style: a hand-painted gouache children's picture-book illustration with soft, visible brush texture. Gentle hand-drawn outlines in warm dark brown (never black), of even medium weight. A muted, warm palette: brick red, mustard yellow, sage green, soft sky blue, cream and warm tan. Rounded, chunky, toy-like shapes with simple forms and no fine detail. Soft, even daylight with a light highlight from the top left, and no hard shadows. No text, no letters, no numbers, no logos, and no faces. Calm and friendly for a three-year-old.
```

### `excavator.png` (replaces the current sprite)

- **Drawn at:** 220×150 (`construction_game.dart:464`). That is 3:2, so draw it about 1.5 times as wide as it is tall.
- **Aspect ratio:** 3:2.
- **Processing:** `python3 tool/process_storybook_assets.py sprite .scratch/playbox-phase-3-polish/pilot/excavator.png .scratch/playbox-phase-3-polish/pilot/processed/excavator.png --width 660 --height 450`

```text
A chunky toy excavator for a children's picture book, side view, facing right. A rounded mustard-yellow cab with one big pale-blue window sits on dark warm-brown caterpillar tracks with two cream wheels showing inside the tracks. A cream-and-brown arm reaches up and out to the right and bends down, ending in a rounded mustard-yellow digging bucket that hangs just above the bottom of the tracks. The whole excavator is about one and a half times as wide as it is tall. Centre it on a plain, flat, pure white background with a wide empty white margin on every side. No ground, no dirt, no shadow, no other objects, no face. Every shape is closed by its outline. Warm Picture-Book style: a hand-painted gouache children's picture-book illustration with soft, visible brush texture. Gentle hand-drawn outlines in warm dark brown (never black), of even medium weight. A muted, warm palette: brick red, mustard yellow, sage green, soft sky blue, cream and warm tan. Rounded, chunky, toy-like shapes with simple forms and no fine detail. Soft, even daylight with a light highlight from the top left, and no hard shadows. No text, no letters, no numbers, no logos, and no faces. Calm and friendly for a three-year-old.
```

### `dump_truck.png` (replaces the current sprite)

- **Drawn at:** 230×146 (`construction_game.dart:465`), about 1.6 times as wide as it is tall.
- **Aspect ratio:** 3:2.
- **The game draws the rocks.** It paints rocks behind the left half of the truck, just above the bed's rim, so the bed must be open-topped and empty.
- **Processing:** `python3 tool/process_storybook_assets.py sprite .scratch/playbox-phase-3-polish/pilot/dump_truck.png .scratch/playbox-phase-3-polish/pilot/processed/dump_truck.png --width 690 --height 438`

```text
A chunky toy dump truck for a children's picture book, side view, facing right. On the right, a rounded brick-red cab with one big pale-blue window. On the left, filling the back half of the truck, a big open-topped mustard-yellow tipping bed, seen from the side, that is completely empty, with its top rim about a quarter of the way down from the top of the truck. A warm-brown chassis with three round dark-brown wheels with cream hubs. The whole truck is about one and a half times as wide as it is tall. Centre it on a plain, flat, pure white background with a wide empty white margin on every side. No rocks, no dirt, no ground, no shadow, no other objects, no face. Every shape is closed by its outline. Warm Picture-Book style: a hand-painted gouache children's picture-book illustration with soft, visible brush texture. Gentle hand-drawn outlines in warm dark brown (never black), of even medium weight. A muted, warm palette: brick red, mustard yellow, sage green, soft sky blue, cream and warm tan. Rounded, chunky, toy-like shapes with simple forms and no fine detail. Soft, even daylight with a light highlight from the top left, and no hard shadows. No text, no letters, no numbers, no logos, and no faces. Calm and friendly for a three-year-old.
```

### `crane.png` (replaces the current sprite)

- **Drawn at:** 196×276 (`construction_game.dart:466`). That is portrait, about 0.7 times as wide as it is tall.
- **Aspect ratio:** 3:4.
- **The game draws the block.** It draws the block hanging from the hook at about 82% of the way across and just under halfway down, so the hook must end there with nothing on it.
- **Processing:** `python3 tool/process_storybook_assets.py sprite .scratch/playbox-phase-3-polish/pilot/crane.png .scratch/playbox-phase-3-polish/pilot/processed/crane.png --width 588 --height 828`

```text
A chunky toy tower crane for a children's picture book, side view, taller than it is wide (about 7 wide by 10 tall). A mustard-yellow lattice tower stands in the left third of the picture on a small, low, warm-brown base. At the top, a small rounded cab with a pale-blue window, and a long mustard-yellow jib reaching right almost to the right edge of the picture, with a short counter-jib and a small brick-red counterweight on the left. From near the right end of the jib, a thin dark cable hangs straight down to a small rounded hook that ends a little above the middle of the picture's height. Nothing hangs on the hook. Centre it on a plain, flat, pure white background with a wide empty white margin on every side. No blocks, no ground, no shadow, no other objects, no face. Every shape is closed by its outline. Warm Picture-Book style: a hand-painted gouache children's picture-book illustration with soft, visible brush texture. Gentle hand-drawn outlines in warm dark brown (never black), of even medium weight. A muted, warm palette: brick red, mustard yellow, sage green, soft sky blue, cream and warm tan. Rounded, chunky, toy-like shapes with simple forms and no fine detail. Soft, even daylight with a light highlight from the top left, and no hard shadows. No text, no letters, no numbers, no logos, and no faces. Calm and friendly for a three-year-old.
```

### `dirt_mound.png` (replaces the current sprite)

- **Drawn at:** 190×108 (`construction_game.dart:275`), about 1.75 times as wide as it is tall. The game draws a flat pit oval under it.
- **Aspect ratio:** 16:9.
- **Processing:** `python3 tool/process_storybook_assets.py sprite .scratch/playbox-phase-3-polish/pilot/dirt_mound.png .scratch/playbox-phase-3-polish/pilot/processed/dirt_mound.png --width 570 --height 324`

```text
A single soft, rounded heap of loose dirt for a children's picture book, side view: one wide, low, dome-shaped mound of warm brown and ochre earth with a flat bottom edge, a few small rounded pebbles and lumps on its surface, and gentle brush texture. The mound is about one and three quarter times as wide as it is tall. Centre it on a plain, flat, pure white background with a wide empty white margin on every side. No ground line, no shadow, no tools, no other objects. Every shape is closed by its outline. Warm Picture-Book style: a hand-painted gouache children's picture-book illustration with soft, visible brush texture. Gentle hand-drawn outlines in warm dark brown (never black), of even medium weight. A muted, warm palette: brick red, mustard yellow, sage green, soft sky blue, cream and warm tan. Rounded, chunky, toy-like shapes with simple forms and no fine detail. Soft, even daylight with a light highlight from the top left, and no hard shadows. No text, no letters, no numbers, no logos, and no faces. Calm and friendly for a three-year-old.
```

### `block_pad.png` (replaces the current sprite)

- **Drawn at:** a 104×120 box at the bottom of its 104×170 component (`construction_game.dart:331`, `:395-396`). The game draws the crane's stacked blocks on top of it, from just above the pad upward.
- **Aspect ratio:** 21:9, or the widest available. The pad itself is about 3:1; processing trims away the extra margin.
- **Generate a low, wide pad, not a tall one.** Today the code stretches this sprite to fill the 104×120 box. 04b's sprite-fit task draws it at its own proportions along the box's bottom edge. A pad drawn tall to fill the box would sit under the blocks instead of beneath them.
- **Processing:** `python3 tool/process_storybook_assets.py sprite .scratch/playbox-phase-3-polish/pilot/block_pad.png .scratch/playbox-phase-3-polish/pilot/processed/block_pad.png --width 312 --height 120`

```text
A small, sturdy wooden stacking pallet for a children's picture book, side view: a low, flat platform of three warm tan wooden planks resting on short chunky cream blocks, with a flat top surface for toy blocks to be stacked on. It is about three times as wide as it is tall. Centre it on a plain, flat, pure white background with a wide empty white margin on every side. No blocks on it, no ground, no shadow, no other objects. Every shape is closed by its outline. Warm Picture-Book style: a hand-painted gouache children's picture-book illustration with soft, visible brush texture. Gentle hand-drawn outlines in warm dark brown (never black), of even medium weight. A muted, warm palette: brick red, mustard yellow, sage green, soft sky blue, cream and warm tan. Rounded, chunky, toy-like shapes with simple forms and no fine detail. Soft, even daylight with a light highlight from the top left, and no hard shadows. No text, no letters, no numbers, no logos, and no faces. Calm and friendly for a three-year-old.
```

---

## 04c: Airplane Sky

The sky scrolls sideways. The two hill layers slide at different speeds for parallax (today's cloud layers use 0.25 and 0.55 of the scroll, `airplane_sky_game.dart:294`, `:303`), so each hill layer must tile seamlessly left to right.

### `airplane_sky_backdrop.png` (the sky)

- **Size:** 1366×1024, opaque. **Aspect ratio:** 4:3.
- **Processing:** `python3 tool/process_storybook_assets.py backdrop .scratch/playbox-phase-3-polish/pilot/airplane_sky_backdrop.png .scratch/playbox-phase-3-polish/pilot/processed/airplane_sky_backdrop.png --width 1366 --height 1024`

```text
A wide open sky background for a children's picture book, 4:3, 1366 by 1024 pixels. Only sky: a soft painted gradient from gentle sky blue at the top to warm pale cream at the bottom, with a soft, round, warm-yellow sun in the upper left, about one sixth of the way down and one quarter of the way across, with a faint glow. No clouds, no hills, no ground, no birds, no aircraft, nothing else. Warm Picture-Book style: a hand-painted gouache children's picture-book illustration with soft, visible brush texture. Gentle hand-drawn outlines in warm dark brown (never black), of even medium weight. A muted, warm palette: brick red, mustard yellow, sage green, soft sky blue, cream and warm tan. Rounded, chunky, toy-like shapes with simple forms and no fine detail. Soft, even daylight with a light highlight from the top left, and no hard shadows. No text, no letters, no numbers, no logos, and no faces. Calm and friendly for a three-year-old.
```

### `airplane_sky_hills_far.png`

- **Size:** a strip 1366 wide, transparent above the hills. **Aspect ratio:** 16:9 or wider.
- **Processing** (a custom command: it keeps the full width, with no side border, so the strip tiles):
  `magick .scratch/playbox-phase-3-polish/pilot/airplane_sky_hills_far.png -alpha set -bordercolor white -border 2x2 -fuzz 10% -fill none -draw "color 0,0 floodfill" -shave 2x2 -resize 1366x -strip PNG32:.scratch/playbox-phase-3-polish/pilot/processed/airplane_sky_hills_far.png`
- **Seam check:** `magick .scratch/playbox-phase-3-polish/pilot/processed/airplane_sky_hills_far.png .scratch/playbox-phase-3-polish/pilot/processed/airplane_sky_hills_far.png +append .scratch/playbox-phase-3-polish/pilot/processed/hills_far_seam.png`. Then look at the middle of the result. If the join shows, regenerate the image or ask Claude to blend it.

```text
A long, wide strip of distant rolling hills for a children's picture book, side view, designed to tile seamlessly from left to right: the hill line meets the left and right edges at exactly the same height, and the bottom edge is a solid fill of hill colour from edge to edge. Three or four gentle, low, rounded hills in soft, pale, misty sage green and blue-green, with very little detail, as if far away. Above the hills, the background is plain, flat, pure white with nothing in it. No trees, no houses, no sky colour, no clouds, no shadow. Every shape is closed by its outline. Warm Picture-Book style: a hand-painted gouache children's picture-book illustration with soft, visible brush texture. Gentle hand-drawn outlines in warm dark brown (never black), of even medium weight. A muted, warm palette: brick red, mustard yellow, sage green, soft sky blue, cream and warm tan. Rounded, chunky, toy-like shapes with simple forms and no fine detail. Soft, even daylight with a light highlight from the top left, and no hard shadows. No text, no letters, no numbers, no logos, and no faces. Calm and friendly for a three-year-old.
```

### `airplane_sky_hills_near.png`

- **Size:** a strip 1366 wide, transparent above the hills. It is lower than the far hills, so it sits at the bottom of the stage. **Aspect ratio:** 21:9, or the widest available.
- **Processing:** `magick .scratch/playbox-phase-3-polish/pilot/airplane_sky_hills_near.png -alpha set -bordercolor white -border 2x2 -fuzz 10% -fill none -draw "color 0,0 floodfill" -shave 2x2 -resize 1366x -strip PNG32:.scratch/playbox-phase-3-polish/pilot/processed/airplane_sky_hills_near.png`
- **Seam check:** `magick .scratch/playbox-phase-3-polish/pilot/processed/airplane_sky_hills_near.png .scratch/playbox-phase-3-polish/pilot/processed/airplane_sky_hills_near.png +append .scratch/playbox-phase-3-polish/pilot/processed/hills_near_seam.png`. Then look at the middle of the result.

```text
A long, wide, low strip of nearby rolling green hills for a children's picture book, side view, designed to tile seamlessly from left to right: the hill line meets the left and right edges at exactly the same height, and the bottom edge is a solid fill of hill colour from edge to edge. Gentle, rounded hills in warm sage and grass green, a little brighter and more detailed than distant hills, with a few small round bushes along the top and tiny cream and pink flower dots scattered lower down on the green, well below the hill line. Above the hills, the background is plain, flat, pure white with nothing in it. No trees, no houses, no sky colour, no clouds, no shadow. Every shape is closed by its outline. Warm Picture-Book style: a hand-painted gouache children's picture-book illustration with soft, visible brush texture. Gentle hand-drawn outlines in warm dark brown (never black), of even medium weight. A muted, warm palette: brick red, mustard yellow, sage green, soft sky blue, cream and warm tan. Rounded, chunky, toy-like shapes with simple forms and no fine detail. Soft, even daylight with a light highlight from the top left, and no hard shadows. No text, no letters, no numbers, no logos, and no faces. Calm and friendly for a three-year-old.
```

### `airplane.png` (replaces the current sprite)

- **Drawn at:** 216×128 (`airplane_sky_controller.dart:137`), about 1.7 times as wide as it is tall. 04c's Rive file adds the spinning propeller; this sprite is the fallback and keeps a painted one.
- **Aspect ratio:** 16:9.
- **Processing:** `python3 tool/process_storybook_assets.py sprite .scratch/playbox-phase-3-polish/pilot/airplane.png .scratch/playbox-phase-3-polish/pilot/processed/airplane.png --width 648 --height 384`

```text
A chunky toy propeller airplane for a children's picture book, side view, flying level and facing right. A rounded soft sky-blue body with one mustard-yellow stripe along its side, a cream bubble canopy, one round cream window, brick-red wings and tail fin, and a brick-red nose cone at the right with a cream two-blade propeller. The whole airplane is about one and three quarter times as wide as it is tall. Centre it on a plain, flat, pure white background with a wide empty white margin on every side. No clouds, no sky, no shadow, no other objects, no face. Every shape is closed by its outline. Warm Picture-Book style: a hand-painted gouache children's picture-book illustration with soft, visible brush texture. Gentle hand-drawn outlines in warm dark brown (never black), of even medium weight. A muted, warm palette: brick red, mustard yellow, sage green, soft sky blue, cream and warm tan. Rounded, chunky, toy-like shapes with simple forms and no fine detail. Soft, even daylight with a light highlight from the top left, and no hard shadows. No text, no letters, no numbers, no logos, and no faces. Calm and friendly for a three-year-old.
```

### `sky_cloud_1.png`

- **Drawn at:** about 167×112. The clouds are tap targets with a 72-unit radius (`airplane_sky_controller.dart:561`), drawn today as four puffs spanning about 2.3 × 1.6 times the radius (`airplane_sky_game.dart:430-435`).
- **Aspect ratio:** 3:2.
- **Background:** flat green, not white, for the same reason as `dig_site_cloud_1.png`.
- **Processing:**
  `magick .scratch/playbox-phase-3-polish/pilot/sky_cloud_1.png -alpha set -fuzz 15% -fill none -draw "color 0,0 floodfill" -trim +repage -bordercolor none -border 16x16 -resize '500x336>' -strip PNG32:.scratch/playbox-phase-3-polish/pilot/processed/sky_cloud_1.png`

```text
A single soft, puffy, rounded cartoon cloud for a children's picture book, made of four rounded bumps with a gently flattened bottom, about one and a half times as wide as it is tall. Cream-white body with a soft pale-blue shading along its underside and a soft, light warm-brown outline all the way round. Centre it on a perfectly flat, even, solid bright green background (#00B140) with no texture and no gradient, with a wide empty green margin on every side. Nothing else in the picture. Warm Picture-Book style: a hand-painted gouache children's picture-book illustration with soft, visible brush texture. Gentle hand-drawn outlines in warm dark brown (never black), of even medium weight. A muted, warm palette: brick red, mustard yellow, sage green, soft sky blue, cream and warm tan. Rounded, chunky, toy-like shapes with simple forms and no fine detail. Soft, even daylight with a light highlight from the top left, and no hard shadows. No text, no letters, no numbers, no logos, and no faces. Calm and friendly for a three-year-old.
```

### `sky_cloud_2.png`

- **Drawn at:** about 167×112. The clouds are tap targets with a 72-unit radius (`airplane_sky_controller.dart:561`), drawn today as four puffs spanning about 2.3 × 1.6 times the radius (`airplane_sky_game.dart:430-435`).
- **Aspect ratio:** 3:2.
- **Background:** flat green, not white, for the same reason as `dig_site_cloud_1.png`.
- **A different shape from `sky_cloud_1.png`,** so that the sky doesn't repeat one cloud.
- **Processing:**
  `magick .scratch/playbox-phase-3-polish/pilot/sky_cloud_2.png -alpha set -fuzz 15% -fill none -draw "color 0,0 floodfill" -trim +repage -bordercolor none -border 16x16 -resize '500x336>' -strip PNG32:.scratch/playbox-phase-3-polish/pilot/processed/sky_cloud_2.png`

```text
A single soft, puffy, rounded cartoon cloud for a children's picture book, made of three rounded bumps, taller in the middle with a gently flattened bottom, about one and a half times as wide as it is tall. Cream-white body with a soft pale-blue shading along its underside and a soft, light warm-brown outline all the way round. Centre it on a perfectly flat, even, solid bright green background (#00B140) with no texture and no gradient, with a wide empty green margin on every side. Nothing else in the picture. Warm Picture-Book style: a hand-painted gouache children's picture-book illustration with soft, visible brush texture. Gentle hand-drawn outlines in warm dark brown (never black), of even medium weight. A muted, warm palette: brick red, mustard yellow, sage green, soft sky blue, cream and warm tan. Rounded, chunky, toy-like shapes with simple forms and no fine detail. Soft, even daylight with a light highlight from the top left, and no hard shadows. No text, no letters, no numbers, no logos, and no faces. Calm and friendly for a three-year-old.
```

### `sky_star.png`

- **Drawn at:** about 96×96. It is a tap target with a 48-unit radius (`airplane_sky_controller.dart:562`).
- **Aspect ratio:** 1:1.
- **Processing:** `python3 tool/process_storybook_assets.py sprite .scratch/playbox-phase-3-polish/pilot/sky_star.png .scratch/playbox-phase-3-polish/pilot/processed/sky_star.png --width 288 --height 288`

```text
A single chunky, friendly five-pointed star for a children's picture book, with soft rounded points, painted in warm golden mustard yellow with a lighter cream highlight on the upper left and a warm brown outline, upright and centred. Centre it on a plain, flat, pure white background with a wide empty white margin on every side. No sparkles, no glow, no shadow, no other objects, no face. Every shape is closed by its outline. Warm Picture-Book style: a hand-painted gouache children's picture-book illustration with soft, visible brush texture. Gentle hand-drawn outlines in warm dark brown (never black), of even medium weight. A muted, warm palette: brick red, mustard yellow, sage green, soft sky blue, cream and warm tan. Rounded, chunky, toy-like shapes with simple forms and no fine detail. Soft, even daylight with a light highlight from the top left, and no hard shadows. No text, no letters, no numbers, no logos, and no faces. Calm and friendly for a three-year-old.
```

### `sky_ribbon.png`

- **What it is:** it replaces the rainbow ring the airplane flies through. That ring is a tall oval, drawn today at about 120×186 for its 74-unit radius (`airplane_sky_controller.dart:563`, `airplane_sky_game.dart:497-502`).
- **Aspect ratio:** 2:3.
- **Processing** (two steps, because the hoop's enclosed centre is not reached by the edge flood-fill):

  ```bash
  python3 tool/process_storybook_assets.py sprite .scratch/playbox-phase-3-polish/pilot/sky_ribbon.png .scratch/playbox-phase-3-polish/pilot/processed/sky_ribbon.png --width 354 --height 558
  read w h < <(magick identify -format "%w %h" .scratch/playbox-phase-3-polish/pilot/processed/sky_ribbon.png)
  magick .scratch/playbox-phase-3-polish/pilot/processed/sky_ribbon.png -fuzz 10% -fill none -draw "color $((w/2)),$((h/2)) floodfill" PNG32:.scratch/playbox-phase-3-polish/pilot/processed/sky_ribbon.png
  ```

```text
A single tall oval hoop made of a soft, wide, gently twisting satin ribbon for a children's picture book, upright, about two thirds as wide as it is tall, with a large empty hole in the middle. The ribbon shades smoothly through pastel rainbow colours: soft pink, peach, butter yellow, mint and powder blue, with a warm brown outline on both its inner and outer edges. Centre it on a plain, flat, pure white background with a wide empty white margin on every side; the hole in the middle is the same plain white. No bow, no loose ends, no sparkles, no shadow, no other objects. Every shape is closed by its outline. Warm Picture-Book style: a hand-painted gouache children's picture-book illustration with soft, visible brush texture. Gentle hand-drawn outlines in warm dark brown (never black), of even medium weight. A muted, warm palette: brick red, mustard yellow, sage green, soft sky blue, cream and warm tan. Rounded, chunky, toy-like shapes with simple forms and no fine detail. Soft, even daylight with a light highlight from the top left, and no hard shadows. No text, no letters, no numbers, no logos, and no faces. Calm and friendly for a three-year-old.
```
