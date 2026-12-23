# Color Sort art prompts

Generated 2026-12-22 with `agy -p` in this scratch folder, then processed
with `tool/process_storybook_assets.py backdrop` (ImageMagick 7). Raw
outputs live in `raw/`, processed PNGs in `processed/`. Cap: two
regenerations per image; sign-off before copying into `assets/images/`.

## `color_sort_playmat.png` (full-screen playmat backdrop)

- **What it is:** the full-screen `1366×1024` Warm Picture-Book tabletop /
  soft woven linen playmat behind the procedural bins and tray pieces.
  Keep the center area calm, light, and uncluttered so the bins, pieces,
  and tray read clearly. Distinct from the Shape Sorter playmat by a
  warmer honey tone and a faint pale-tan woven dot texture.
- **Aspect ratio:** 4:3.
- **Processing:** `python3 tool/process_storybook_assets.py backdrop .scratch/color-sort-art/raw/color_sort_playmat_raw.jpg .scratch/color-sort-art/processed/color_sort_playmat.png --width 1366 --height 1024`

```text
A top-down overhead view of a cozy nursery playroom wooden tabletop with a large, soft, warm honey-cream woven linen playmat centred on it, leaving a subtle border of sunlit warm honey-oak wood floorboards or table edge around the outer margins. The linen playmat has a gentle, calm, uncluttered woven honey-cream-and-oatmeal fabric texture with a very faint pale-tan woven dot pattern and soft rounded corners with a subtle stitched warm-tan border, with gentle sunlit warmth from the top left. No toys, no puzzle pieces, no baskets, no clutter, no people, and no harsh shadows—just the calm empty linen playmat on the warm wood surface so colorful wooden sorting pieces can rest on top of it. Warm Picture-Book style: a hand-painted gouache children's picture-book illustration with soft, visible brush texture. Gentle hand-drawn outlines in warm dark brown (never black), of even medium weight. A muted, warm palette: brick red, mustard yellow, sage green, soft sky blue, cream and warm tan. Rounded, chunky, toy-like shapes with simple forms and no fine detail. Soft, even daylight with a light highlight from the top left, and no hard shadows. No text, no letters, no numbers, no logos, and no faces. Calm and friendly for a three-year-old.
```

## `home_color_sort.png` (Home Hub tile)

- **What it is:** the Home Hub card art for Color Sort — three chunky
  wooden sorting baskets in red, blue and green with colorful loose
  sorting pieces in front, on the cream playmat. Matches the interim
  Python-drawn tile's composition.
- **Aspect ratio:** 4:3 (processed to 648×498).
- **Processing:** `python3 tool/process_storybook_assets.py backdrop .scratch/color-sort-art/raw/home_color_sort_raw.jpg .scratch/color-sort-art/processed/home_color_sort.png --width 648 --height 498`

```text
A cheerful children's picture-book illustration of three chunky wooden sorting baskets standing side by side on a warm cream woven linen playmat, each basket painted in a bright color — brick red on the left, soft sky blue in the middle, sage green on the right — each with a colored rim and a few colorful wooden sorting pieces peeking out of the top. In front of the baskets, a row of four loose chunky wooden sorting pieces in brick red, mustard yellow, soft sky blue and sage green, with gentle highlight dots. Warm honey-oak wood floorboards visible around the edges of the playmat. No people, no text, no letters, no numbers, no logos, and no faces. Warm Picture-Book style: a hand-painted gouache children's picture-book illustration with soft, visible brush texture. Gentle hand-drawn outlines in warm dark brown (never black), of even medium weight. A muted, warm palette: brick red, mustard yellow, sage green, soft sky blue, cream and warm tan. Rounded, chunky, toy-like shapes with simple forms and no fine detail. Soft, even daylight with a light highlight from the top left, and no hard shadows. Calm and friendly for a three-year-old.
```
