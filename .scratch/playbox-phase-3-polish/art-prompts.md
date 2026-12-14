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
- **Processing:** the 1152×864 raw output was upscaled to 1366×1024 (exactly 4:3, so no crop). The upscale command was not recorded. Don't crop or resize it further. Part 3's registration check (`docs/plan/2026-12-09-feat-worlds-rollout-foundation-part-3-plan.md`, step 3b) measures whether anything moved, and records the result in this file. If the check fails, try once more, or stop: sway then moves to 04b.

```text
Edit this exact image. Remove the big leafy tree on the right side and the four small white clouds in the sky. Paint in what was behind them so it looks as if they were never there: continue the sky's soft blue-to-cream gradient where the clouds were, and continue the green hills and the low round bushes along the hill line where the tree stood, with the sandy ground running straight across underneath. Match the existing gouache brush texture and colours exactly. Do not move, resize, recolour or redraw anything else: the red firehouse, its roof and door, the hills, the bushes on the left, the ground and the sky must stay exactly where they are, pixel for pixel. Keep the same 4:3 framing and the same size, 1366 by 1024. No new objects, no text.
```

#### Registration and layers (part 3, 2026-12-09)

Registration result: PASS (user-accepted deviation, 2026-12-09). The components check failed as the plan wrote it, and the user accepted the plate anyway. Details:
- **Components, plan's mask** (12% gray, whole image), area ≥ 400: `9: 401x596+965+212` (the tree) and `12: 100x76+375+405` (the firehouse roof outline, outside every box). The clouds don't register at 12%.
- **Why the deviation was accepted:** component 12 is a 1px outline difference along the roof, most likely from `agy`'s 1152×864 JPEG being upscaled. The base keeps the original outside the holes, so it never ships. Local shift probes (60 px patch searched in a ±8 px window) found 0 px at the roof, mid hill, bushes and ground, and (−3,+1) on the smooth hill near the tree, where horizontal shift is poorly constrained. The hill line at the tree hole's edge shows no step.
- **Cloud boxes** came from a second mask: the largest per-channel difference, 6% threshold, cropped to the sky band (y < 420), so it is not a whole-image check. Components: tree `357x209+1009+211`, clouds `287x97+120+246`, `126x50+477+347`, `277x102+622+206`, `139x64+903+180`, and the roof peak strip `242x16+181+404` (the same firehouse outline).
- **Mean difference** outside the five boxes, each grown by 24 px: 0.00678227 ÷ white fraction 0.717629 = **0.00945** (limit 0.03).
- **Result check:** the shipped base plus the shipped layers at their offsets, against the original: mean 0.000503, max 0.0412 (from the soft layer edges). Every cloud layer's edge rows and columns have max alpha ≤ 1/255. The tree layer is 417×590, so it reaches x 1376, 10 px past the frame edge.

Commands (ImageMagick 7, in a scratch folder holding `original.png` = the approved backdrop and `plate.png`):

```bash
# plan's mask and components
magick original.png plate.png -compose difference -composite -colorspace gray -threshold 12% -morphology Close Disk:6 mask.png
magick mask.png -define connected-components:verbose=true -define connected-components:area-threshold=400 -connected-components 8 null:
# cloud mask: largest per-channel difference
magick original.png plate.png -compose difference -composite -separate -evaluate-sequence max diffmax.png
magick diffmax.png -crop 1366x420+0+0 +repage -threshold 6% -morphology Close Disk:6 m6.png
magick m6.png -define connected-components:verbose=true -define connected-components:area-threshold=400 -connected-components 8 null:
# mean difference outside the boxes grown by 24 px
magick -size 1366x1024 xc:white -fill black -draw "rectangle 941,188 1389,831 rectangle 879,156 1065,267 rectangle 598,182 922,331 rectangle 96,222 430,366 rectangle 453,323 626,420" keep.png
magick original.png plate.png -compose difference -composite -colorspace gray keep.png -compose multiply -composite -format "%[fx:mean]" info:
magick keep.png -format "%[fx:mean]" info:
# tree mask: plan's mask inside the tree box, dilated 3 px, cut at the ground line (y 795)
magick -size 1366x1024 xc:black -fill white -draw "rectangle 965,212 1365,794" treebox.png
magick mask.png treebox.png -compose multiply -composite -morphology Dilate Disk:3 -fill black -draw "rectangle 0,795 1365,1023" treemask.png
# base: plate inside the tree mask and the softened grown cloud boxes, original everywhere else
magick -size 1366x1024 xc:black -fill white -draw "rectangle 879,156 1065,267 rectangle 598,182 922,331 rectangle 96,222 430,366 rectangle 453,323 626,420" -blur 0x6 cloudholes.png
magick treemask.png cloudholes.png -compose lighten -composite holes.png
magick original.png plate.png holes.png -compose over -composite -alpha off PNG24:fire_station_backdrop.png
# tree layer: original through the softened tree mask, with a 3 px margin, then 10 px of the
# frame-edge column replicated on the right so rocking never opens a gap at the frame edge
magick treemask.png -blur 0x1 treealpha.png
magick original.png treealpha.png -alpha off -compose copy-opacity -composite -crop 407x590+959+206 +repage tree_core.png
magick tree_core.png \( tree_core.png -crop 1x590+406+0 +repage -scale 10x590! \) +append fire_station_tree.png
# cloud layers: each cloud's own 6% component (tight box CB), dilated 4 px and softened,
# cropped to that box grown by 10 px, so no layer picks up a neighbour's rim
magick diffmax.png -threshold 6% -morphology Close Disk:6 cloudraw.png
magick -size 1366x1024 xc:black -fill white -draw "rectangle 120,246 406,342" own1.png
magick cloudraw.png own1.png -compose multiply -composite -morphology Dilate Disk:4 -blur 0x2 ca1.png
magick original.png ca1.png -alpha off -compose copy-opacity -composite -crop 307x117+110+236 +repage fire_station_cloud_1.png
magick -size 1366x1024 xc:black -fill white -draw "rectangle 477,347 602,396" own2.png
magick cloudraw.png own2.png -compose multiply -composite -morphology Dilate Disk:4 -blur 0x2 ca2.png
magick original.png ca2.png -alpha off -compose copy-opacity -composite -crop 146x70+467+337 +repage fire_station_cloud_2.png
magick -size 1366x1024 xc:black -fill white -draw "rectangle 622,206 898,307" own3.png
magick cloudraw.png own3.png -compose multiply -composite -morphology Dilate Disk:4 -blur 0x2 ca3.png
magick original.png ca3.png -alpha off -compose copy-opacity -composite -crop 297x122+612+196 +repage fire_station_cloud_3.png
magick -size 1366x1024 xc:black -fill white -draw "rectangle 903,180 1041,243" own4.png
magick cloudraw.png own4.png -compose multiply -composite -morphology Dilate Disk:4 -blur 0x2 ca4.png
magick original.png ca4.png -alpha off -compose copy-opacity -composite -crop 159x84+893+170 +repage fire_station_cloud_4.png
# local shift probes: a 60 px patch of the original searched in a 76 px window of the plate; "@ 8,8" means 0 px shift
for xy in 250,420 400,420 520,640 900,620 1000,720 60,740 700,880; do
  x=${xy%%,*}; y=${xy##*,}
  magick original.png -crop 60x60+$x+$y +repage patch.png
  magick plate.png -crop 76x76+$((x-8))+$((y-8)) +repage win.png
  magick compare -metric RMSE -subimage-search win.png patch.png null:
done
# trunk base: white columns of treemask.png on row 780 (1152-1273, centre 1212); the ground line's darkest row is y 795
magick treemask.png -crop 401x1+965+780 +repage -depth 8 txt:-
magick original.png -crop 200x11+700+790 +repage -colorspace gray -scale 1x11! -depth 8 txt:-
# result check: shipped base + layers at rest against the original
magick fire_station_backdrop.png fire_station_cloud_1.png -geometry +110+236 -composite fire_station_cloud_2.png -geometry +467+337 -composite fire_station_cloud_3.png -geometry +612+196 -composite fire_station_cloud_4.png -geometry +893+170 -composite fire_station_tree.png -geometry +959+206 -composite -crop 1366x1024+0+0 +repage rest_check.png
magick original.png rest_check.png -compose difference -composite -colorspace gray -format "mean=%[fx:mean] max=%[fx:maxima]\n" info:
# layer sizes and max alpha on each edge column/row (left, right, top, bottom), for each layer file F
for F in fire_station_tree.png fire_station_cloud_1.png fire_station_cloud_2.png fire_station_cloud_3.png fire_station_cloud_4.png; do
  w=$(magick identify -format %w $F); h=$(magick identify -format %h $F)
  echo "$F ${w}x${h}"
  magick $F -alpha extract -crop 1x$h+0+0 -format "L=%[fx:maxima] " info:
  magick $F -alpha extract -crop 1x$h+$((w-1))+0 -format "R=%[fx:maxima] " info:
  magick $F -alpha extract -crop ${w}x1+0+0 -format "T=%[fx:maxima] " info:
  magick $F -alpha extract -crop ${w}x1+0+$((h-1)) -format "B=%[fx:maxima]\n" info:
done
```

The user approved the base and the five layers on 2026-12-09, before they were copied into `assets/images/`. The base replaced `fire_station_backdrop.png` under the same name.

---

## 04b: Dig Site

Stage layout (1366×1024): the painted ground line is at y ≈ 690. The vehicles, dirt mounds and block stack are drawn by the game in the yard at y ≈ 700-850. So the backdrop's yard must stay empty.

### Generated 2026-12-10 (04b)

All seven images were made with `agy`, which returned JPEGs in about 35 s each. The raw files are `pilot/<name>_raw.jpg` and the finished ones are in `pilot/processed/`. **Approved by the user on 2026-12-10**, all seven. Part 2 copied them into `assets/images/` unchanged on the same day. Review sheets: `pilot/dig_site_review_day.png` (the assembled scene) and `pilot/dig_site_review_images.png`.

- **First try:** backdrop, tree, cloud, dump truck.
- **Second try, with a changed prompt:** the crane (its hook hung too low), the dirt mound (too flat, with coloured specks) and the block pad (coloured pegs). The prompts used are below; they replace the ones in the entries that follow. The first attempts were not kept.
- **Not supported:** `agy` has no 21:9. The pad used 16:9, the mound 3:2 and the crane 2:3.
- **Extra processing:** the backdrop's white paper corners are cropped off. The crane's cable is lengthened by 60 px so that the hook meets the block the game draws. The white inside the crane's lattice and between the tree's branches is removed.

`crane`, 2:3:

```text
A chunky toy tower crane for a children's picture book, side view, much taller than it is wide: a tall, narrow picture, 7 wide by 10 tall, with a tall tower and a short jib. A mustard-yellow lattice tower stands in the left third of the picture on a small, low, warm-brown base. At the top, a small rounded cab with a pale-blue window, and a short, sturdy mustard-yellow jib reaching right, with a short counter-jib and a small brick-red counterweight on the left. From partway along the jib, about three quarters of the way out, a very short dark cable hangs down to a small rounded hook close under the jib; the hook is high up, in the top third of the picture, well above the middle. Nothing hangs on the hook. Centre it on a plain, flat, pure white background with a wide empty white margin on every side. No blocks, no ground, no shadow, no other objects, no face. Every shape is closed by its outline. Warm Picture-Book style: a hand-painted gouache children's picture-book illustration with soft, visible brush texture. Gentle hand-drawn outlines in warm dark brown (never black), of even medium weight. A muted, warm palette: brick red, mustard yellow, sage green, soft sky blue, cream and warm tan. Rounded, chunky, toy-like shapes with simple forms and no fine detail. Soft, even daylight with a light highlight from the top left, and no hard shadows. No text, no letters, no numbers, no logos, and no faces. Calm and friendly for a three-year-old.
```

`dirt_mound`, 3:2:

```text
A single soft, rounded heap of loose dirt for a children's picture book, side view: one tall, plump, steep-sided dome-shaped mound, like a scoop of ice cream of warm brown and ochre earth with a flat bottom edge, a few small rounded pebbles and lumps on its surface, and gentle brush texture. The mound is tall and rounded: only one and a half times as wide as it is tall. It is all earth brown, with no coloured specks. Centre it on a plain, flat, pure white background with a wide empty white margin on every side. No ground line, no shadow, no tools, no other objects. Every shape is closed by its outline. Warm Picture-Book style: a hand-painted gouache children's picture-book illustration with soft, visible brush texture. Gentle hand-drawn outlines in warm dark brown (never black), of even medium weight. A muted, warm palette: brick red, mustard yellow, sage green, soft sky blue, cream and warm tan. Rounded, chunky, toy-like shapes with simple forms and no fine detail. Soft, even daylight with a light highlight from the top left, and no hard shadows. No text, no letters, no numbers, no logos, and no faces. Calm and friendly for a three-year-old.
```

`block_pad`, 16:9:

```text
A small, sturdy wooden stacking pallet for a children's picture book, side view: a low, flat platform of three warm tan wooden planks resting on three short chunky cream wooden feet, seen exactly from the side at eye level so that the top surface is a straight line, with a flat top surface for toy blocks to be stacked on. It is about three times as wide as it is tall. Plain wood only: no pegs, no bolts, no coloured dots. Centre it on a plain, flat, pure white background with a wide empty white margin on every side. No blocks on it, no ground, no shadow, no other objects. Every shape is closed by its outline. Warm Picture-Book style: a hand-painted gouache children's picture-book illustration with soft, visible brush texture. Gentle hand-drawn outlines in warm dark brown (never black), of even medium weight. A muted, warm palette: brick red, mustard yellow, sage green, soft sky blue, cream and warm tan. Rounded, chunky, toy-like shapes with simple forms and no fine detail. Soft, even daylight with a light highlight from the top left, and no hard shadows. No text, no letters, no numbers, no logos, and no faces. Calm and friendly for a three-year-old.
```

Commands, from `pilot/`:

```bash
sprite() { python3 ../../../tool/process_storybook_assets.py sprite "$1" "$2" --width 1400 --height 1400; }
# keys out every near-white pixel, not just the connected background
keyed() { magick "$1" -alpha set -fuzz "$3" -transparent white -channel A -morphology Erode Disk:1 -blur 0x0.6 -level 15%,95% +channel -trim +repage -strip PNG32:"$2"; }

magick dig_site_backdrop_raw.jpg -crop 1112x834+20+15 +repage /tmp/bd.png
python3 ../../../tool/process_storybook_assets.py backdrop /tmp/bd.png processed/dig_site_backdrop.png --width 1366 --height 1024

# crane: lengthen the cable, repaint the window highlights, paint out the faint base shadow, then key
magick crane_raw.jpg \( crane_raw.jpg -crop 55x150+577+360 +repage \) -geometry +577+420 -composite \( crane_raw.jpg -crop 55x1+577+355 +repage -scale '55x62!' \) -geometry +577+359 -composite /tmp/c1.png
magick /tmp/c1.png \( /tmp/c1.png -crop 128x95+232+222 +repage -fuzz 20% -fill '#d5e8ee' -opaque white \) -geometry +232+222 -composite -fill white -draw "polygon 100,1120 166,1120 166,1158 313,1170 393,1138 393,1100 520,1100 520,1247 100,1247" /tmp/c2.png
keyed /tmp/c2.png /tmp/crane.png 18%
magick /tmp/crane.png -resize 588x828 -background none -gravity southeast -extent 588x828 PNG32:processed/crane.png

keyed dig_site_tree_raw.jpg /tmp/tree.png 12%
magick /tmp/tree.png -resize 600x PNG32:processed/dig_site_tree.png

sprite dump_truck_raw.jpg /tmp/dt.png; magick /tmp/dt.png -trim +repage -resize 690x438 -background none -gravity south -extent 690x438 PNG32:processed/dump_truck.png
sprite dirt_mound_raw.jpg /tmp/dm.png; magick /tmp/dm.png -trim +repage -resize 570x324 -background none -gravity south -extent 570x324 PNG32:processed/dirt_mound.png
sprite block_pad_raw.jpg /tmp/bp.png; magick /tmp/bp.png -trim +repage -resize 312x PNG32:processed/block_pad.png

magick dig_site_cloud_1_raw.jpg -alpha set -fuzz 15% -fill none -draw "color 0,0 floodfill" -trim +repage -resize 520x PNG32:processed/dig_site_cloud_1.png
```

The entries below are the original briefs. Where one disagrees with this section on a prompt, aspect ratio, size or command, this section is what shipped.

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

**Skipped (user decision, 2026-12-10).** The current sprite is already gouache and is the same image as the Home Hub toy, so it stays. Don't generate this one.

- **Drawn at:** 220×150 (`rive_actor_contracts.dart`). That is 3:2, so draw it about 1.5 times as wide as it is tall.
- **Aspect ratio:** 3:2.
- **Processing:** `python3 tool/process_storybook_assets.py sprite .scratch/playbox-phase-3-polish/pilot/excavator.png .scratch/playbox-phase-3-polish/pilot/processed/excavator.png --width 660 --height 450`

```text
A chunky toy excavator for a children's picture book, side view, facing right. A rounded mustard-yellow cab with one big pale-blue window sits on dark warm-brown caterpillar tracks with two cream wheels showing inside the tracks. A cream-and-brown arm reaches up and out to the right and bends down, ending in a rounded mustard-yellow digging bucket that hangs just above the bottom of the tracks. The whole excavator is about one and a half times as wide as it is tall. Centre it on a plain, flat, pure white background with a wide empty white margin on every side. No ground, no dirt, no shadow, no other objects, no face. Every shape is closed by its outline. Warm Picture-Book style: a hand-painted gouache children's picture-book illustration with soft, visible brush texture. Gentle hand-drawn outlines in warm dark brown (never black), of even medium weight. A muted, warm palette: brick red, mustard yellow, sage green, soft sky blue, cream and warm tan. Rounded, chunky, toy-like shapes with simple forms and no fine detail. Soft, even daylight with a light highlight from the top left, and no hard shadows. No text, no letters, no numbers, no logos, and no faces. Calm and friendly for a three-year-old.
```

### `dump_truck.png` (replaces the current sprite)

- **Drawn at:** 230×146 (`rive_actor_contracts.dart`), about 1.6 times as wide as it is tall.
- **Aspect ratio:** 3:2.
- **The game draws the rocks.** It paints rocks behind the left half of the truck, just above the bed's rim, so the bed must be open-topped and empty.
- **Processing:** `python3 tool/process_storybook_assets.py sprite .scratch/playbox-phase-3-polish/pilot/dump_truck.png .scratch/playbox-phase-3-polish/pilot/processed/dump_truck.png --width 690 --height 438`

```text
A chunky toy dump truck for a children's picture book, side view, facing right. On the right, a rounded brick-red cab with one big pale-blue window. On the left, filling the back half of the truck, a big open-topped mustard-yellow tipping bed, seen from the side, that is completely empty, with its top rim about a quarter of the way down from the top of the truck. A warm-brown chassis with three round dark-brown wheels with cream hubs. The whole truck is about one and a half times as wide as it is tall. Centre it on a plain, flat, pure white background with a wide empty white margin on every side. No rocks, no dirt, no ground, no shadow, no other objects, no face. Every shape is closed by its outline. Warm Picture-Book style: a hand-painted gouache children's picture-book illustration with soft, visible brush texture. Gentle hand-drawn outlines in warm dark brown (never black), of even medium weight. A muted, warm palette: brick red, mustard yellow, sage green, soft sky blue, cream and warm tan. Rounded, chunky, toy-like shapes with simple forms and no fine detail. Soft, even daylight with a light highlight from the top left, and no hard shadows. No text, no letters, no numbers, no logos, and no faces. Calm and friendly for a three-year-old.
```

### `crane.png` (replaces the current sprite)

- **Drawn at:** 196×276 (`rive_actor_contracts.dart`). That is portrait, about 0.7 times as wide as it is tall.
- **Aspect ratio:** 3:4.
- **The game draws the block.** It draws the block hanging from the hook at about 82% of the way across and just under halfway down, so the hook must end there with nothing on it.
- **Processing:** `python3 tool/process_storybook_assets.py sprite .scratch/playbox-phase-3-polish/pilot/crane.png .scratch/playbox-phase-3-polish/pilot/processed/crane.png --width 588 --height 828`

```text
A chunky toy tower crane for a children's picture book, side view, taller than it is wide (about 7 wide by 10 tall). A mustard-yellow lattice tower stands in the left third of the picture on a small, low, warm-brown base. At the top, a small rounded cab with a pale-blue window, and a long mustard-yellow jib reaching right almost to the right edge of the picture, with a short counter-jib and a small brick-red counterweight on the left. From near the right end of the jib, a thin dark cable hangs straight down to a small rounded hook that ends a little above the middle of the picture's height. Nothing hangs on the hook. Centre it on a plain, flat, pure white background with a wide empty white margin on every side. No blocks, no ground, no shadow, no other objects, no face. Every shape is closed by its outline. Warm Picture-Book style: a hand-painted gouache children's picture-book illustration with soft, visible brush texture. Gentle hand-drawn outlines in warm dark brown (never black), of even medium weight. A muted, warm palette: brick red, mustard yellow, sage green, soft sky blue, cream and warm tan. Rounded, chunky, toy-like shapes with simple forms and no fine detail. Soft, even daylight with a light highlight from the top left, and no hard shadows. No text, no letters, no numbers, no logos, and no faces. Calm and friendly for a three-year-old.
```

### `dirt_mound.png` (replaces the current sprite)

- **Drawn at:** 190×108 (`DirtMoundComponent` in `construction_game.dart`), about 1.75 times as wide as it is tall. The game draws a flat pit oval under it.
- **Aspect ratio:** 16:9.
- **Processing:** `python3 tool/process_storybook_assets.py sprite .scratch/playbox-phase-3-polish/pilot/dirt_mound.png .scratch/playbox-phase-3-polish/pilot/processed/dirt_mound.png --width 570 --height 324`

```text
A single soft, rounded heap of loose dirt for a children's picture book, side view: one wide, low, dome-shaped mound of warm brown and ochre earth with a flat bottom edge, a few small rounded pebbles and lumps on its surface, and gentle brush texture. The mound is about one and three quarter times as wide as it is tall. Centre it on a plain, flat, pure white background with a wide empty white margin on every side. No ground line, no shadow, no tools, no other objects. Every shape is closed by its outline. Warm Picture-Book style: a hand-painted gouache children's picture-book illustration with soft, visible brush texture. Gentle hand-drawn outlines in warm dark brown (never black), of even medium weight. A muted, warm palette: brick red, mustard yellow, sage green, soft sky blue, cream and warm tan. Rounded, chunky, toy-like shapes with simple forms and no fine detail. Soft, even daylight with a light highlight from the top left, and no hard shadows. No text, no letters, no numbers, no logos, and no faces. Calm and friendly for a three-year-old.
```

### `block_pad.png` (replaces the current sprite)

- **Drawn at:** a 104×120 box at the bottom of its 104×170 component (`CraneBlockStackComponent` in `construction_game.dart`). The game draws the crane's stacked blocks on top of it, from just above the pad upward.
- **Aspect ratio:** 21:9, or the widest available. The pad itself is about 3:1; processing trims away the extra margin.
- **Generate a low, wide pad, not a tall one.** Today the code stretches this sprite to fill the 104×120 box. 04b's sprite-fit task draws it at its own proportions along the box's bottom edge. A pad drawn tall to fill the box would sit under the blocks instead of beneath them.
- **Processing:** `python3 tool/process_storybook_assets.py sprite .scratch/playbox-phase-3-polish/pilot/block_pad.png .scratch/playbox-phase-3-polish/pilot/processed/block_pad.png --width 312 --height 120`

```text
A small, sturdy wooden stacking pallet for a children's picture book, side view: a low, flat platform of three warm tan wooden planks resting on short chunky cream blocks, with a flat top surface for toy blocks to be stacked on. It is about three times as wide as it is tall. Centre it on a plain, flat, pure white background with a wide empty white margin on every side. No blocks on it, no ground, no shadow, no other objects. Every shape is closed by its outline. Warm Picture-Book style: a hand-painted gouache children's picture-book illustration with soft, visible brush texture. Gentle hand-drawn outlines in warm dark brown (never black), of even medium weight. A muted, warm palette: brick red, mustard yellow, sage green, soft sky blue, cream and warm tan. Rounded, chunky, toy-like shapes with simple forms and no fine detail. Soft, even daylight with a light highlight from the top left, and no hard shadows. No text, no letters, no numbers, no logos, and no faces. Calm and friendly for a three-year-old.
```

---

## 04c: Airplane Sky

The sky scrolls sideways. The two hill layers slide at different speeds for parallax (today's cloud layers use 0.25 and 0.55 of the scroll, `AirplaneSkyBackdrop` in `airplane_sky_game.dart`), so each hill layer must tile seamlessly left to right.

### Generated 2026-12-11 (04c part 2)

All eight images were made with `agy` on the first try, and **approved by the user on 2026-12-11** from one review sheet (`pilot/airplane_sky_review_day.png`, `_night.png` and `_images.png`, built by `pilot/airplane_sky_review.sh`). They were copied into `assets/images/` unchanged. The raw files are `pilot/<name>_raw.jpg`; `agy` returned 1152×864 for 4:3, 1344×756 for 16:9, 1248×832 for 3:2, 832×1248 for 2:3 and 1024×1024 for 1:1.

- **Checks run before showing:** the sky had no white corners, so no crop; the strips came out 2732×338 (far) and 2732×351 (near), above the 304 and 174 px minimums; the ribbon's centre alpha is 0.
- **Clouds:** the command left a one-pixel green fringe (about 940 flagged pixels each). A despill pass, with green clamped to the larger of red and blue, took it to 0 without a regeneration:

  ```bash
  magick processed/sky_cloud_$c.png \( +clone -alpha off -channel G -fx "min(g,max(r,b))" +channel \) \( -clone 0 -alpha extract \) -delete 0 -compose copy-opacity -composite -strip PNG32:processed/sky_cloud_$c.png
  ```

- **Sky:** `python3 tool/process_storybook_assets.py backdrop pilot/airplane_sky_backdrop_raw.jpg pilot/processed/airplane_sky_backdrop.png --width 1366 --height 1024`. The other processing commands are the ones in each entry below, run with the raw JPEG as the input.
- **Placement:** the plan's starting values were kept; the review sheet shows them.

### `airplane_sky_backdrop.png` (the sky)

- **Size:** 1366×1024, opaque. **Aspect ratio:** 4:3.
- **Processing:** `python3 tool/process_storybook_assets.py backdrop .scratch/playbox-phase-3-polish/pilot/airplane_sky_backdrop.png .scratch/playbox-phase-3-polish/pilot/processed/airplane_sky_backdrop.png --width 1366 --height 1024`

```text
A wide open sky background for a children's picture book, 4:3, 1366 by 1024 pixels. Only sky: a soft painted gradient from gentle sky blue at the top to warm pale cream at the bottom. No sun, no clouds, no hills, no ground, no birds, no aircraft, nothing else. Warm Picture-Book style: a hand-painted gouache children's picture-book illustration with soft, visible brush texture. Gentle hand-drawn outlines in warm dark brown (never black), of even medium weight. A muted, warm palette: brick red, mustard yellow, sage green, soft sky blue, cream and warm tan. Rounded, chunky, toy-like shapes with simple forms and no fine detail. Soft, even daylight with a light highlight from the top left, and no hard shadows. No text, no letters, no numbers, no logos, and no faces. Calm and friendly for a three-year-old.
```

### `sky_sun.png`

- **Drawn at:** 150 px wide. It is its own image so that it can fade out with Wind-Down. Painted into the sky, the night tint would leave a grey disc beside the moon.
- **Aspect ratio:** 1:1.
- **Processing:** `python3 tool/process_storybook_assets.py sprite .scratch/playbox-phase-3-polish/pilot/sky_sun_raw.jpg .scratch/playbox-phase-3-polish/pilot/processed/sky_sun.png --width 360 --height 360`

```text
A single soft, round sun for a children's picture book: a plain, chunky warm-yellow circle with a lighter cream highlight on its upper left and a soft warm-brown outline all the way round. Centre it on a plain, flat, pure white background with a wide empty white margin on every side. No rays, no glow, no shadow, no other objects, no face. Warm Picture-Book style: a hand-painted gouache children's picture-book illustration with soft, visible brush texture. Gentle hand-drawn outlines in warm dark brown (never black), of even medium weight. A muted, warm palette: brick red, mustard yellow, sage green, soft sky blue, cream and warm tan. Rounded, chunky, toy-like shapes with simple forms and no fine detail. Soft, even daylight with a light highlight from the top left, and no hard shadows. No text, no letters, no numbers, no logos, and no faces. Calm and friendly for a three-year-old.
```

### Hill strips: processing (both)

`agy` has no 21:9, so both strips are asked for at 16:9. The command keeps the full width, with no side border, and trims the top edge only: a plain `-trim` would also remove the solid hill at the bottom. It then mirrors the strip (`image + flipped image`) so that its left and right edges always match; asking the image tool for a seamless strip is unreliable. It was tried on a synthetic hill on 2026-12-10: the result was 2732 px wide and its edges matched exactly. Where the mirror joins, two slopes can meet in a V, which reads as one hill in front of another.

```bash
# from .scratch/playbox-phase-3-polish/pilot; N is airplane_sky_hills_far or airplane_sky_hills_near
magick ${N}_raw.jpg -alpha set -bordercolor white -border 2x2 -fuzz 10% -fill none -draw "color 0,0 floodfill" -shave 2x2 \
  -channel A -morphology Erode Disk:0.7 -blur 0x0.6 -level 15%,95% +channel +fuzz \
  -define trim:edges=north -trim +repage -resize 1366x -strip PNG32:/tmp/$N.png
magick /tmp/$N.png \( +clone -flop \) +append -strip PNG32:processed/$N.png
```

### `airplane_sky_hills_far.png`

- **Size:** 2732 wide after mirroring, transparent above the hills; at least 304 px tall (`magick identify`). **Aspect ratio:** 16:9.
- **Processing:** the hill strip command above, with `N=airplane_sky_hills_far`.

```text
A long, wide strip of distant rolling hills for a children's picture book, side view, designed to tile seamlessly from left to right: the hill line meets the left and right edges at exactly the same height, and the bottom edge is a solid fill of hill colour from edge to edge. Three or four gentle, low, rounded hills in soft, pale, misty sage green and blue-green, with very little detail, as if far away. Above the hills, the background is plain, flat, pure white with nothing in it. No trees, no houses, no sky colour, no clouds, no shadow. Every shape is closed by its outline. Warm Picture-Book style: a hand-painted gouache children's picture-book illustration with soft, visible brush texture. Gentle hand-drawn outlines in warm dark brown (never black), of even medium weight. A muted, warm palette: brick red, mustard yellow, sage green, soft sky blue, cream and warm tan. Rounded, chunky, toy-like shapes with simple forms and no fine detail. Soft, even daylight with a light highlight from the top left, and no hard shadows. No text, no letters, no numbers, no logos, and no faces. Calm and friendly for a three-year-old.
```

### `airplane_sky_hills_near.png`

- **Size:** 2732 wide after mirroring, transparent above the hills; at least 174 px tall (`magick identify`). It is lower than the far hills, so it sits at the bottom of the stage. **Aspect ratio:** 16:9.
- **Processing:** the hill strip command above, with `N=airplane_sky_hills_near`.

```text
A long, wide, low strip of nearby rolling green hills for a children's picture book, side view, designed to tile seamlessly from left to right: the hill line meets the left and right edges at exactly the same height, and the bottom edge is a solid fill of hill colour from edge to edge. Gentle, rounded hills in warm sage and grass green, a little brighter and more detailed than distant hills, with a few small round bushes along the top and tiny cream and pink flower dots scattered lower down on the green, well below the hill line. Above the hills, the background is plain, flat, pure white with nothing in it. No trees, no houses, no sky colour, no clouds, no shadow. Every shape is closed by its outline. Warm Picture-Book style: a hand-painted gouache children's picture-book illustration with soft, visible brush texture. Gentle hand-drawn outlines in warm dark brown (never black), of even medium weight. A muted, warm palette: brick red, mustard yellow, sage green, soft sky blue, cream and warm tan. Rounded, chunky, toy-like shapes with simple forms and no fine detail. Soft, even daylight with a light highlight from the top left, and no hard shadows. No text, no letters, no numbers, no logos, and no faces. Calm and friendly for a three-year-old.
```

### `airplane.png` (replaces the current sprite)

**Skipped (user decision, 2026-12-10).** The current sprite is already gouache and is the same image as the Home Hub toy, so it stays. Don't generate this one.

Its propeller was cut into `airplane_propeller.png` instead, so the game can spin it, and both images were padded to the 216×128 box's shape. These commands made them, from the untouched `home_airplane_sky.png`:

```bash
# from the repo root
mkdir -p .scratch/playbox-phase-3-polish/pilot/processed && cd .scratch/playbox-phase-3-polish/pilot/processed
src=../../../../assets/images/home_airplane_sky.png
fit=(-compose over -crop 620x305+10+10 +repage -background none -gravity center -extent 620x367 -strip)
blades=(
  -draw "polygon 572,40 639,40 639,150 612,149 591,147 589,136 584,120 572,105"
  -draw "polygon 593,200 612,200 639,203 639,310 578,310 578,240 586,222 590,210"
)
mask=(-alpha off -colorspace gray -threshold 50%)
magick -size 640x325 xc:black -fill white "${blades[@]}" "${mask[@]}" /tmp/blades.png
# the plane keeps 2 px of each blade's root, so scaling can't open a seam at the hub
magick -size 640x325 xc:black -fill white "${blades[@]}" \
  -fill black -draw "rectangle 589,145 639,202" "${mask[@]}" /tmp/cutaway.png
magick $src \( $src -alpha extract /tmp/blades.png -compose multiply -composite \) \
  -alpha off -compose copy-opacity -composite "${fit[@]}" PNG32:airplane_propeller.png
magick $src \( $src -alpha extract \( /tmp/cutaway.png -negate \) -compose multiply -composite \) \
  -alpha off -compose copy-opacity -composite "${fit[@]}" PNG32:airplane.png
```

- **Drawn at:** 216×128 (`AirplaneSkyController.defaultAirplaneSize`), about 1.7 times as wide as it is tall.
- **Aspect ratio:** 16:9.
- **Processing:** `python3 tool/process_storybook_assets.py sprite .scratch/playbox-phase-3-polish/pilot/airplane.png .scratch/playbox-phase-3-polish/pilot/processed/airplane.png --width 648 --height 384`

```text
A chunky toy propeller airplane for a children's picture book, side view, flying level and facing right. A rounded soft sky-blue body with one mustard-yellow stripe along its side, a cream bubble canopy, one round cream window, brick-red wings and tail fin, and a brick-red nose cone at the right with a cream two-blade propeller. The whole airplane is about one and three quarter times as wide as it is tall. Centre it on a plain, flat, pure white background with a wide empty white margin on every side. No clouds, no sky, no shadow, no other objects, no face. Every shape is closed by its outline. Warm Picture-Book style: a hand-painted gouache children's picture-book illustration with soft, visible brush texture. Gentle hand-drawn outlines in warm dark brown (never black), of even medium weight. A muted, warm palette: brick red, mustard yellow, sage green, soft sky blue, cream and warm tan. Rounded, chunky, toy-like shapes with simple forms and no fine detail. Soft, even daylight with a light highlight from the top left, and no hard shadows. No text, no letters, no numbers, no logos, and no faces. Calm and friendly for a three-year-old.
```

### `sky_cloud_1.png`

- **Drawn at:** about 167×112. The clouds are tap targets with a 72-unit radius (`airplane_sky_controller.dart`), drawn today as four puffs spanning about 2.3 × 1.6 times the radius (`SkyTargetsLayer._renderCloud`).
- **Aspect ratio:** 3:2.
- **Background:** flat green, not white, for the same reason as `dig_site_cloud_1.png`.
- **Processing:**
  `magick .scratch/playbox-phase-3-polish/pilot/sky_cloud_1.png -alpha set -fuzz 15% -fill none -draw "color 0,0 floodfill" -trim +repage -bordercolor none -border 16x16 -resize '500x336>' -strip PNG32:.scratch/playbox-phase-3-polish/pilot/processed/sky_cloud_1.png`

```text
A single soft, puffy, rounded cartoon cloud for a children's picture book, made of four rounded bumps with a gently flattened bottom, about one and a half times as wide as it is tall. Cream-white body with a soft pale-blue shading along its underside and a soft, light warm-brown outline all the way round. Centre it on a perfectly flat, even, solid bright green background (#00B140) with no texture and no gradient, with a wide empty green margin on every side. Nothing else in the picture. Warm Picture-Book style: a hand-painted gouache children's picture-book illustration with soft, visible brush texture. Gentle hand-drawn outlines in warm dark brown (never black), of even medium weight. A muted, warm palette: brick red, mustard yellow, sage green, soft sky blue, cream and warm tan. Rounded, chunky, toy-like shapes with simple forms and no fine detail. Soft, even daylight with a light highlight from the top left, and no hard shadows. No text, no letters, no numbers, no logos, and no faces. Calm and friendly for a three-year-old.
```

### `sky_cloud_2.png`

- **Drawn at:** about 167×112. The clouds are tap targets with a 72-unit radius (`airplane_sky_controller.dart`), drawn today as four puffs spanning about 2.3 × 1.6 times the radius (`SkyTargetsLayer._renderCloud`).
- **Aspect ratio:** 3:2.
- **Background:** flat green, not white, for the same reason as `dig_site_cloud_1.png`.
- **A different shape from `sky_cloud_1.png`,** so that the sky doesn't repeat one cloud.
- **Processing:**
  `magick .scratch/playbox-phase-3-polish/pilot/sky_cloud_2.png -alpha set -fuzz 15% -fill none -draw "color 0,0 floodfill" -trim +repage -bordercolor none -border 16x16 -resize '500x336>' -strip PNG32:.scratch/playbox-phase-3-polish/pilot/processed/sky_cloud_2.png`

```text
A single soft, puffy, rounded cartoon cloud for a children's picture book, made of three rounded bumps, taller in the middle with a gently flattened bottom, about one and a half times as wide as it is tall. Cream-white body with a soft pale-blue shading along its underside and a soft, light warm-brown outline all the way round. Centre it on a perfectly flat, even, solid bright green background (#00B140) with no texture and no gradient, with a wide empty green margin on every side. Nothing else in the picture. Warm Picture-Book style: a hand-painted gouache children's picture-book illustration with soft, visible brush texture. Gentle hand-drawn outlines in warm dark brown (never black), of even medium weight. A muted, warm palette: brick red, mustard yellow, sage green, soft sky blue, cream and warm tan. Rounded, chunky, toy-like shapes with simple forms and no fine detail. Soft, even daylight with a light highlight from the top left, and no hard shadows. No text, no letters, no numbers, no logos, and no faces. Calm and friendly for a three-year-old.
```

### `sky_star.png`

- **Drawn at:** about 96×96. It is a tap target with a 48-unit radius (`airplane_sky_controller.dart`).
- **Aspect ratio:** 1:1.
- **Processing:** `python3 tool/process_storybook_assets.py sprite .scratch/playbox-phase-3-polish/pilot/sky_star.png .scratch/playbox-phase-3-polish/pilot/processed/sky_star.png --width 288 --height 288`

```text
A single chunky, friendly five-pointed star for a children's picture book, with soft rounded points, painted in warm golden mustard yellow with a lighter cream highlight on the upper left and a warm brown outline, upright and centred. Centre it on a plain, flat, pure white background with a wide empty white margin on every side. No sparkles, no glow, no shadow, no other objects, no face. Every shape is closed by its outline. Warm Picture-Book style: a hand-painted gouache children's picture-book illustration with soft, visible brush texture. Gentle hand-drawn outlines in warm dark brown (never black), of even medium weight. A muted, warm palette: brick red, mustard yellow, sage green, soft sky blue, cream and warm tan. Rounded, chunky, toy-like shapes with simple forms and no fine detail. Soft, even daylight with a light highlight from the top left, and no hard shadows. No text, no letters, no numbers, no logos, and no faces. Calm and friendly for a three-year-old.
```

### `sky_ribbon.png`

- **What it is:** it replaces the rainbow ring the airplane flies through. That ring is a tall oval, drawn today at about 120×186 for its 74-unit radius (`SkyTargetsLayer._renderRainbowRing`).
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

---

## 05a: Shape Sorter

### `shape_sorter_playmat.png` (full-screen playmat backdrop)

- **What it is:** the full-screen `1366×1024` Warm Picture-Book tabletop / soft woven linen playmat behind the procedural wooden puzzle board (`ShapeSorterBoardComponent` sits centered in `108..1258, 168..938`). Keep the center area calm, light, and uncluttered so the wooden board, cutouts, and blocks read clearly.
- **Aspect ratio:** 4:3.
- **Processing:** `python3 tool/process_storybook_assets.py backdrop .scratch/playbox-phase-3-polish/pilot/shape_sorter_playmat.png .scratch/playbox-phase-3-polish/pilot/processed/shape_sorter_playmat.png --width 1366 --height 1024`

```text
A top-down overhead view of a cozy nursery playroom wooden tabletop with a large, soft, warm cream woven linen playmat centred on it, leaving a subtle border of sunlit warm honey-oak wood floorboards or table edge around the outer margins. The linen playmat has a gentle, calm, uncluttered woven cream-and-oatmeal fabric texture with soft rounded corners and a subtle stitched warm-tan border, with gentle sunlit warmth from the top left. No toys, no puzzle pieces, no blocks, no clutter, no people, and no harsh shadows—just the calm empty linen playmat on the warm wood surface so wooden puzzle pieces can rest on top of it. Warm Picture-Book style: a hand-painted gouache children's picture-book illustration with soft, visible brush texture. Gentle hand-drawn outlines in warm dark brown (never black), of even medium weight. A muted, warm palette: brick red, mustard yellow, sage green, soft sky blue, cream and warm tan. Rounded, chunky, toy-like shapes with simple forms and no fine detail. Soft, even daylight with a light highlight from the top left, and no hard shadows. No text, no letters, no numbers, no logos, and no faces. Calm and friendly for a three-year-old.
```

---

## 05b: Move & Go

### `move_forest_backdrop.png` (Forest Trail horizon & meadow backdrop)

- **Aspect ratio:** 4:3.
- **Processing:** `python3 tool/process_storybook_assets.py backdrop .scratch/playbox-phase-3-polish/pilot/move_forest_backdrop.png .scratch/playbox-phase-3-polish/pilot/processed/move_forest_backdrop.png --width 1366 --height 1024`

```text
A wide landscape children's picture-book woodland scene with a soft morning sky in the top third, gentle rolling sage-green hills and distant painted pine silhouettes along the horizon line about one third down from the top, and an open, calm sunlit sage-green meadow stretching across the lower two thirds with a soft open clearing down the middle. No characters, no close-up trees blocking the center, no animals, no text. Warm Picture-Book style: a hand-painted gouache children's picture-book illustration with soft, visible brush texture. Gentle hand-drawn outlines in warm dark brown (never black), of even medium weight. A muted, warm palette: brick red, mustard yellow, sage green, soft sky blue, cream and warm tan. Rounded, chunky, toy-like shapes with simple forms and no fine detail. Soft, even daylight with a light highlight from the top left, and no hard shadows. No text, no letters, no numbers, no logos, and no faces. Calm and friendly for a three-year-old.
```

### `move_city_backdrop.png` (Storybook City Street horizon & sidewalk backdrop)

- **Aspect ratio:** 4:3.
- **Processing:** `python3 tool/process_storybook_assets.py backdrop .scratch/playbox-phase-3-polish/pilot/move_city_backdrop.png .scratch/playbox-phase-3-polish/pilot/processed/move_city_backdrop.png --width 1366 --height 1024`

```text
A wide landscape children's picture-book storybook city street scene with a soft pastel blue sky and fluffy cream clouds in the top third, a distant row of colorful multi-story city buildings, painted brick townhouses, corner shopfronts with striped awnings, and apartment rooftops forming a lively city skyline along the horizon line about one third down from the top, and open warm cream-and-oatmeal cobblestone avenue and sidewalks stretching cleanly across the lower two thirds with a wide open street down the center. No cars, no people, no close-up buildings blocking the center, no signs, no text. Warm Picture-Book style: a hand-painted gouache children's picture-book illustration with soft, visible brush texture. Gentle hand-drawn outlines in warm dark brown (never black), of even medium weight. A muted, warm palette: brick red, mustard yellow, sage green, soft sky blue, cream and warm tan. Rounded, chunky, toy-like shapes with simple forms and no fine detail. Soft, even daylight with a light highlight from the top left, and no hard shadows. No text, no letters, no numbers, no logos, and no faces. Calm and friendly for a three-year-old.
```

### `move_forest_pine.png` (roadside pine tree prop)

- **Aspect ratio:** 3:4.
- **Processing:** `python3 tool/process_storybook_assets.py sprite .scratch/playbox-phase-3-polish/pilot/move_forest_pine.png .scratch/playbox-phase-3-polish/pilot/processed/move_forest_pine.png --width 260 --height 360`

```text
A single rounded, friendly layered pine tree for a children's picture book, with three soft scalloped tiers of sage-green foliage and a short sturdy warm-brown trunk, closed warm-brown outline all the way round. Centre it on a plain, flat, pure white background with a wide empty white margin on every side. No ground line, no shadow, no other objects. Warm Picture-Book style: a hand-painted gouache children's picture-book illustration with soft, visible brush texture. Gentle hand-drawn outlines in warm dark brown (never black), of even medium weight. A muted, warm palette: brick red, mustard yellow, sage green, soft sky blue, cream and warm tan. Rounded, chunky, toy-like shapes with simple forms and no fine detail. Soft, even daylight with a light highlight from the top left, and no hard shadows. No text, no letters, no numbers, no logos, and no faces. Calm and friendly for a three-year-old.
```

### `move_city_shop.png` (roadside storybook cottage shop prop)

- **Aspect ratio:** 3:4.
- **Processing:** `python3 tool/process_storybook_assets.py sprite .scratch/playbox-phase-3-polish/pilot/move_city_shop.png .scratch/playbox-phase-3-polish/pilot/processed/move_city_shop.png --width 280 --height 340`

```text
A single cozy painted storybook town cottage shopfront facing forward, with a warm cream plaster wall, a brick-red pitched roof, a rounded wooden door, and a small flower-box window, closed warm-brown outline all the way round. Centre it on a plain, flat, pure white background with a wide empty white margin on every side. No ground line, no shadow, no text, no sign lettering. Warm Picture-Book style: a hand-painted gouache children's picture-book illustration with soft, visible brush texture. Gentle hand-drawn outlines in warm dark brown (never black), of even medium weight. A muted, warm palette: brick red, mustard yellow, sage green, soft sky blue, cream and warm tan. Rounded, chunky, toy-like shapes with simple forms and no fine detail. Soft, even daylight with a light highlight from the top left, and no hard shadows. No text, no letters, no numbers, no logos, and no faces. Calm and friendly for a three-year-old.
```

### `move_obstacle_boulder.png`, `move_obstacle_log.png`, `move_obstacle_branch.png`, `move_obstacle_log_arch.png`, `move_obstacle_car.png`, `move_obstacle_person.png`, `move_obstacle_pet.png`, `move_obstacle_awning.png`, `move_obstacle_traffic_light.png`

- **Aspect ratios:** `1:1` (boulder, car, person, pet, traffic_light) and `4:3` (log, branch, log_arch, awning).
- **Processing:** `python3 tool/process_storybook_assets.py sprite` to `260×220` / `320×220` matching each obstacle's draw box.


---

## #56: Fire Station Rescue art pass

Generated 2026-12-12 to 2026-12-13 with `agy`, one call per image, each approved by the user before it went into `assets/images/`, except the two parallax strips. The far skyline strip was committed locally (ecac999) before the user saw it, then approved on 2026-12-13; the "approved" in that commit's subject is inaccurate. The near strip was copied into `assets/images/` and wired in before the user saw it, then approved on 2026-12-13 before it was committed (addcd24). The sky reuses `airplane_sky_backdrop.png` (user decision, no call). One extra `agy` attempt for the dog failed with HTTP 503 "No capacity available" and made no image.

Processing: `python3 tool/process_storybook_assets.py sprite <raw> <out> --width <w> --height <h>`, then `magick <out> -trim +repage`. Extra steps:

- **House:** the window glass is flood-filled to transparent (`-fuzz 14% -fill none -draw "color 547,414 floodfill"`), so the bear cub shows through from behind.
- **Dog:** the tail is split into its own layer of the same size: the tail mask is `rectangle 0,0 115,205` plus `ellipse 55,205 42,17`, the body keeps the rest, and the tail turns about (55, 205).
- **Bell:** the white inside the hanging loop is flood-filled to transparent at (140, 81).
- **Strips:** a white border on the top and sides only (not the bottom), a flood fill from the corner, trim the top, resize to 1366 wide, then mirror (`image + flopped image`) to 2732 wide. For the skyline, the alpha is also filled down each column (`-morphology Dilate "1x400+0+0:1,1,..."`) so the pale back buildings stay opaque. For the near strip, the grass below the trees is cropped to 50 px first (`-crop 1344x690+0+0`).

### `fire_station_building.png` (16:9)

```text
A children's picture-book fire station building, seen straight from the front with no perspective, as a flat facade. The building is twice as wide as it is tall and fills most of the picture. Brick-red walls with cream trim and a flat cream cornice along the top. Across the upper part of the front, a long, plain, blank cream sign band with nothing written on it. One very large, wide, open garage bay in the middle: it spans the middle two thirds of the building's width, starts about one third of the way down from the roof, and runs all the way to the bottom edge of the building. The bay door is rolled fully up and out of sight, and the inside of the bay is a plain, flat, very dark warm brown, completely empty. A cream frame surrounds the bay opening. On each side of the bay, one small square window with a pale-blue pane and a cream frame. The bottom edge of the building is one straight horizontal line. Centre the building on a plain, flat, pure white background with a wide empty white margin on every side. No ground, no road, no grass, no shadow, no trucks, no people, no animals, no bell, no flag, no other objects. Every shape is closed by its outline. Warm Picture-Book style: a hand-painted gouache children's picture-book illustration with soft, visible brush texture. Gentle hand-drawn outlines in warm dark brown (never black), of even medium weight. A muted, warm palette: brick red, mustard yellow, sage green, soft sky blue, cream and warm tan. Rounded, chunky, toy-like shapes with simple forms and no fine detail. Soft, even daylight with a light highlight from the top left, and no hard shadows. No text, no letters, no numbers, no logos, and no faces. Calm and friendly for a three-year-old.
```

### `fire_station_house.png` (16:9)

```text
A cosy little one-storey family house for a children's picture book, seen straight from the front with no perspective, as a flat facade. The house is a little less than twice as wide as it is tall, including its roof, and fills most of the picture. Warm cream walls and a simple brick-red triangular roof with a single peak in the middle; the roof takes up the top third of the house. In the middle of the front wall, low down near the bottom, one big wide window with a mustard-yellow frame, a sill and two open shutters in sage green; the window is about one third of the house's width, its bottom edge sits a little above the bottom of the wall, and its glass is a plain, flat, soft sky blue, empty, with nothing behind it. It is clearly a window, not a door. The wall above the window and on both sides of it is plain and empty, with no other windows, no door and no decorations. The bottom edge of the house is one straight horizontal line. Centre the house on a plain, flat, pure white background with a wide empty white margin on every side. No fire, no flames, no smoke, no ground, no grass, no path, no fence, no chimney smoke, no shadow, no people, no animals, no other objects. Every shape is closed by its outline. Warm Picture-Book style: a hand-painted gouache children's picture-book illustration with soft, visible brush texture. Gentle hand-drawn outlines in warm dark brown (never black), of even medium weight. A muted, warm palette: brick red, mustard yellow, sage green, soft sky blue, cream and warm tan. Rounded, chunky, toy-like shapes with simple forms and no fine detail. Soft, even daylight with a light highlight from the top left, and no hard shadows. No text, no letters, no numbers, no logos, and no faces. Calm and friendly for a three-year-old.
```

### `fire_station_flame.png` (3:4)

```text
One single friendly cartoon flame for a children's picture book, standing upright, a little taller than it is wide: a rounded teardrop shape with a soft, wide rounded bottom and two or three gentle rounded licks curling up to one soft point at the top. A warm orange outer flame with a smaller mustard-yellow inner flame inside it, near the bottom. Soft and cosy, not scary, with no sparks, no smoke and no embers. The flame fills most of the height of the picture. Centre it on a plain, flat, pure white background with a wide empty white margin on every side. No ground, no logs, no wood, no candle, no shadow, no glow, no other objects, no face. Every shape is closed by its outline. Warm Picture-Book style: a hand-painted gouache children's picture-book illustration with soft, visible brush texture. Gentle hand-drawn outlines in warm dark brown (never black), of even medium weight. A muted, warm palette: brick red, mustard yellow, sage green, soft sky blue, cream and warm tan. Rounded, chunky, toy-like shapes with simple forms and no fine detail. Soft, even daylight with a light highlight from the top left, and no hard shadows. No text, no letters, no numbers, no logos, and no faces. Calm and friendly for a three-year-old.
```

### `fire_station_cat_tree.png` (1:1)

```text
One friendly tree for a children's picture book, side view, in a square picture. A sturdy warm-brown trunk stands in the right third of the picture and runs straight down to a flat, level bottom edge. A round, leafy sage-green crown sits on top of the trunk, in the upper right of the picture only. From the trunk, a little below the middle of the picture's height, one long, thick, perfectly level branch reaches straight out to the left, almost to the left edge of the picture, and ends in a rounded tip. The branch is bare, smooth and flat on top, wide enough for a kitten to sit on, with no leaves, no twigs and nothing on it. The space above the left half of the branch is empty, with no leaves. Centre the tree on a plain, flat, pure white background with a wide empty white margin on every side. No ground, no grass, no roots spreading out, no shadow, no animals, no cat, no birds, no fruit, no other objects, no face. Every shape is closed by its outline. Warm Picture-Book style: a hand-painted gouache children's picture-book illustration with soft, visible brush texture. Gentle hand-drawn outlines in warm dark brown (never black), of even medium weight. A muted, warm palette: brick red, mustard yellow, sage green, soft sky blue, cream and warm tan. Rounded, chunky, toy-like shapes with simple forms and no fine detail. Soft, even daylight with a light highlight from the top left, and no hard shadows. No text, no letters, no numbers, no logos, and no faces. Calm and friendly for a three-year-old.
```

### `fire_station_dog.png+fire_station_dog_tail.png` (4:3)

```text
One friendly fire-station dog for a children's picture book, standing on all four legs, seen exactly from the side and facing right. A cream-coloured coat with a few large, round, warm-brown spots, floppy warm-brown ears, a simple happy face with dot eyes and a small dark nose, and a mustard-yellow collar. Its short, thick tail sticks straight up from the top of its rump, on the left, clearly apart from the body, with empty white space on both sides of the tail. The body is a little wider than the dog is tall. Centre the dog on a plain, flat, pure white background with a wide empty white margin on every side. No ground, no grass, no shadow, no bowl, no ball, no hat, no other objects, no other animals. Every shape is closed by its outline. Warm Picture-Book style: a hand-painted gouache children's picture-book illustration with soft, visible brush texture. Gentle hand-drawn outlines in warm dark brown (never black), of even medium weight. A muted, warm palette: brick red, mustard yellow, sage green, soft sky blue, cream and warm tan. Rounded, chunky, toy-like shapes with simple forms and no fine detail. Soft, even daylight with a light highlight from the top left, and no hard shadows. No text, no letters, no numbers and no logos. Calm and friendly for a three-year-old.
```

### `fire_station_bell.png` (3:4)

```text
One old-fashioned fire-station bell for a children's picture book, seen from the side, hanging straight down, a little taller than it is wide. A small, short warm-brown iron bracket at the very top, with the bell hanging just below it. A rounded, chunky mustard-yellow brass bell with a gently flared rim at the bottom, and a small round clapper showing just below the rim. A soft highlight on the bell's upper left. Centre it on a plain, flat, pure white background with a wide empty white margin on every side. No wall, no rope, no chain, no ground, no shadow, no motion lines, no other objects, no face. Every shape is closed by its outline. Warm Picture-Book style: a hand-painted gouache children's picture-book illustration with soft, visible brush texture. Gentle hand-drawn outlines in warm dark brown (never black), of even medium weight. A muted, warm palette: brick red, mustard yellow, sage green, soft sky blue, cream and warm tan. Rounded, chunky, toy-like shapes with simple forms and no fine detail. Soft, even daylight with a light highlight from the top left, and no hard shadows. No text, no letters, no numbers, no logos, and no faces. Calm and friendly for a three-year-old.
```

### `fire_station_skyline.png` (16:9)

```text
A long, wide strip of a distant small-town skyline for a children's picture book, straight-on side view with a flat bottom. A continuous row of simple, chunky, rounded-corner town buildings standing side by side and touching, with no gaps between them: a mix of low and tall blocks, a couple with simple pitched roofs, one small clock-less tower, each with only a few small plain square windows. The buildings fill only the bottom half of the picture, with their tops at different heights, and the bottom edge of the picture is a solid fill of building colour from the left edge to the right edge. Soft, pale, misty colours as if far away: dusty blue-grey, pale lavender-grey and soft sage, with pale cream windows and very little detail. Above the buildings, the background is plain, flat, pure white with nothing in it. No trees, no cars, no people, no sky colour, no clouds, no sun, no shadow, no signs. Every shape is closed by its outline. Warm Picture-Book style: a hand-painted gouache children's picture-book illustration with soft, visible brush texture. Gentle hand-drawn outlines in warm dark brown (never black), of even medium weight. A muted, warm palette: brick red, mustard yellow, sage green, soft sky blue, cream and warm tan. Rounded, chunky, toy-like shapes with simple forms and no fine detail. Soft, even daylight with a light highlight from the top left, and no hard shadows. No text, no letters, no numbers, no logos, and no faces. Calm and friendly for a three-year-old.
```

### `fire_station_near_strip.png` (16:9)

```text
A long, wide, low strip of a friendly neighbourhood edge for a children's picture book, straight-on side view with a flat bottom. Along the bottom, a continuous low bank of soft grass-green lawn runs from the left edge to the right edge, and the bottom edge of the picture is a solid fill of that green from edge to edge. Standing on the lawn, spaced out along it: four or five round, leafy, sage-green and grass-green trees with short brown trunks, and two small, simple cottages with cream walls, brick-red pitched roofs, one small window and a small door, a few round bushes between them. The trees and cottages fill only the bottom third of the picture and are all about the same height. Above them, the background is plain, flat, pure white with nothing in it. No road, no fences, no cars, no people, no animals, no sky colour, no clouds, no sun, no shadow, no signs. Every shape is closed by its outline. Warm Picture-Book style: a hand-painted gouache children's picture-book illustration with soft, visible brush texture. Gentle hand-drawn outlines in warm dark brown (never black), of even medium weight. A muted, warm palette: brick red, mustard yellow, sage green, soft sky blue, cream and warm tan. Rounded, chunky, toy-like shapes with simple forms and no fine detail. Soft, even daylight with a light highlight from the top left, and no hard shadows. No text, no letters, no numbers, no logos, and no faces. Calm and friendly for a three-year-old.
```

### `fire_station_need_house_fire.png` (1:1)

```text
A tiny, bold picture-book icon of a house on fire, for a small picture bubble a toddler must read at a glance. A small, chunky house seen straight from the front: cream walls, a big brick-red triangular roof, and one small square window with a pale-blue pane. One single big, friendly orange flame with a mustard-yellow middle rises from the right side of the roof. Very simple shapes, thick outlines, no small details, filling most of the square picture. Soft and friendly, not scary: no smoke, no sparks, no embers. Centre it on a plain, flat, pure white background with an empty white margin on every side. No ground, no grass, no shadow, no circle or frame around it, no other objects, no people, no animals, no face. Every shape is closed by its outline. Warm Picture-Book style: a hand-painted gouache children's picture-book illustration with soft, visible brush texture. Gentle hand-drawn outlines in warm dark brown (never black), of even, bold weight. A muted, warm palette: brick red, mustard yellow, sage green, soft sky blue, cream and warm tan. Rounded, chunky, toy-like shapes with simple forms and no fine detail. Soft, even daylight with a light highlight from the top left, and no hard shadows. No text, no letters, no numbers, no logos, and no faces. Calm and friendly for a three-year-old.
```

### `fire_station_need_cat_tree.png` (1:1)

```text
A tiny, bold picture-book icon of a kitten stuck up a tree, for a small picture bubble a toddler must read at a glance. A small, chunky tree: a short warm-brown trunk on the right, a round sage-green leafy crown on top, and one thick, level branch reaching out to the left. A small orange tabby kitten sits on the end of the branch, seen from the side, with a simple round head, two pointed ears and a curled tail. Very simple shapes, thick outlines, no small details, filling most of the square picture. Centre it on a plain, flat, pure white background with an empty white margin on every side. No ground, no grass, no ladder, no shadow, no circle or frame around it, no other objects, no people, no other animals. Every shape is closed by its outline. Warm Picture-Book style: a hand-painted gouache children's picture-book illustration with soft, visible brush texture. Gentle hand-drawn outlines in warm dark brown (never black), of even, bold weight. A muted, warm palette: brick red, mustard yellow, sage green, soft sky blue, cream and warm tan. Rounded, chunky, toy-like shapes with simple forms and no fine detail. Soft, even daylight with a light highlight from the top left, and no hard shadows. No text, no letters, no numbers and no logos. Calm and friendly for a three-year-old.
```

