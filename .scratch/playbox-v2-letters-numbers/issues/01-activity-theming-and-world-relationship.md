# Activity theming and relationship to Worlds

Type: grilling
Status: resolved

## Question

Should v2 letters and numbers **Activities** be standalone themed experiences (for example, a dedicated Alphabet Board and Counting Garden), woven into Playbox's existing **Worlds** (for example, counting fire trucks in Fire Station or digging up letters in Dig Site), or a hybrid of both? How should a non-reading 3-year-old conceptually experience the boundary between an open-ended **World** and a guided **Activity**?

## Answer

1. **Peer destinations on Home Hub:** **Activities** are top-level peers alongside **Worlds**, launched directly from the **Home Hub** (not nested inside Fire Station or Dig Site). This gives a 3-year-old a clear mental boundary between open-ended free play and guided prompt play.
2. **Consistent exit gesture:** Every **Activity** reuses the same top-left **0.8-second press-and-hold Home button** (`HomeHoldButton`) used in `WorldStageView`, preserving uniform muscle memory and palm-brush protection.
3. **Complete mode independence:** **Worlds** and **Activities** are completely decoupled—**Activities** never gate, lock, or require earning **Toys** or perks in **Worlds** (and vice versa).
4. **Cohesive visual theming:** **Activities** use clean, uncluttered stages (so letters and numbers stand out clearly) while reusing familiar Playbox-style tactile props (trucks, blocks, stars) as countable/interactive objects rather than rigidly skinning each Activity to a single **World**.
5. **Unmistakable entry cue:** Tapping an **Activity** card from the **Home Hub** plays a distinct, gentle Activity entry chime (separate from **World** sirens/beeps), opens the focused stage, and immediately speaks the first prompt—no silent start screen or extra "Play" tap required.
6. **Glossary boundary:** Updated **Home Hub** in `GLOSSARY.md` to cover launching both **Worlds** and **Activities**; **Toy** and **Hotspot** remain scoped strictly to open-ended **Worlds** so guided **Activity** elements get clean, distinct vocabulary when the lineup is designed.
