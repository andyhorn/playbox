# 14: Spoken voice clips (A–Z, 1–10) and Activity sprite/Drop Zone asset pipeline

**What to build:** Generate, audition (with a trim/clarity gate on the 26 isolated US phonics), and bundle the ~130–145 mono AAC-LC `.m4a` spoken clips (`A–Z` names, phonics, anchor phrases, `1–10`, and prompts), plus the 30 net-new Warm Picture-Book PNGs (missing anchor icons, 6 rotating **Count Play** props, 3 open-top **Drop Zones**, and `home_count_play.png`).

**Blocked by:** 13 (VoicePort, bundled Andika font, and shared ActivityStageView shell)

**Status:** ready-for-agent

- [ ] All ~130–145 spoken voice clips are bundled as 64–96 kbps mono `.m4a` (with WAV masters checked in outside the app bundle) and pass an audition/trim check for clean isolated US phonics.
- [ ] All 26 US-phonics anchor icons resolve to existing Warm Picture-Book PNGs (reusing matching v1 **World** sprites where applicable).
- [ ] The 6 rotating **Count Play** props, 3 open-top **Drop Zones** (`Dump Truck Bed`, `Toy Crate`, `Woven Basket`), and `home_count_play.png` are bundled as Warm Picture-Book PNGs and approved.
- [ ] Automated asset tests verify every referenced PNG and `.m4a` voice clip exists and is valid.
