# 16: Number Find Activity (1–10 loop on the shared Find core)

**What to build:** Build the full **Number Find** **Activity** playable end-to-end for `1–5` (default) and `1–10` (excluding `0`), reusing the shared Find controller and **Choice Tile** stage from **Letter Find** with **Andika Bold** open-top `4`, mirror-safe distractors, progressive miss spotlight, 5-prompt finale, Quiet Mode, and Wind-Down behavior.

**Blocked by:** 15 (Letter Find Activity — shared Find controller and Choice Tile stage)

**Status:** ready-for-agent

- [ ] **Number Find** presents 3 oversized ivory **Choice Tiles** using **Andika Bold 700** (open-top `4`) for `1–5` by default or `1–10` when expanded, excluding `0`.
- [ ] Distractor selection avoids mirror/visual pairs and repeats across a shuffle-bag round.
- [ ] Success celebration, Miss 1 / Miss 2 / Miss 3+ spotlight, idle nudges, `350ms` bounce debounce, 5-prompt finale, Quiet Mode, and Wind-Down match **Letter Find** behavior.
- [ ] Controller and Flame tests verify `1–5` and `1–10` range selection, open-top `4` rendering, and end-to-end Find loop.
