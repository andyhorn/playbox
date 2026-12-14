# Handoff: a local sound-effects tool and skill

**Goal:** a small CLI plus a Claude skill that generates realistic sound effects on this Mac from a text caption. It should feel like `voice-tools` and the `voice-tts` skill, but for SFX: make a few takes, let the user listen and pick one, then finish the pick (trim, fade, loudness-match, convert) into a game-ready WAV.

This came out of the Playbox Fire Station sound review (2026-12-14). Everything below was run and checked in that session unless it is marked **unconfirmed**.

## Why

Playbox's synthesized SFX (`tool/generate_sfx.py`, pure-Python oscillators) were rejected by ear for anything organic. The dog barks sounded "like very early video game attempts", and the horn was "fuzzy/buzzy". The same cues made with an open-weight text-to-audio model were accepted.

## What works today (no new installs)

- **Runtime:** `mlx-audio` 0.6.10, already installed as a uv tool at `~/.local/share/uv/tools/mlx-audio`. It provides `~/.local/bin/mlx_audio.music.generate`, whose help says "Generate music or sound effects from a caption".
- **Model:** `mlx-community/stable-audio-3-small-sfx`, Stability's SFX-tuned Stable Audio 3 Small, already converted to MLX. It is a 3.5 GB download into `~/.cache/huggingface/hub`, not gated, and now cached. The first download took about 5 minutes, unauthenticated.
- **Command:**
  ```bash
  mlx_audio.music.generate --model mlx-community/stable-audio-3-small-sfx \
    --caption "A single friendly medium-sized dog barking twice, woof woof, close up, clean recording, no background noise" \
    --duration 2 --seed 1 --steps 24 --output take.wav
  ```
- **Output:** stereo, 44.1 kHz, 16-bit WAV, exactly `--duration` seconds long. A 2 s clip takes about 3 s at 8 steps and about 5 s at 48 steps, with the model loaded per call.
- **Other flags:** `--cfg-scale`, which defaults to 1.0 (the model is distilled, so guidance is off), `--negative-prompt`, and `--verbose`.

## What we learned by ear

1. **Steps matter a lot.** The default is 8 steps, and horns came out buzzy at 8. Re-rendering the same caption and seed at **24 steps** sounded clearly better to the user. 48 steps was also rendered, but no clear win over 24 was established. Recommend 24 as the default.
2. **Seeds give little variety.** Five seeds of one bark caption all sounded "the same, but with an increasing pause between the two barks". Measured, the first bark started at 140–160 ms in every take, and the second at 600, 860, 780, 1120 and 1240 ms. Cross-correlation with take 1 was only 0.41–0.49, so the files do differ, but not to the ear. **For choice, vary the caption, not the seed.** The tool should make N takes from N caption variants, or offer that.
3. **Caption style that worked:** say what the thing is, plus "close up, clean recording, no background noise". Concrete words help, such as "honking twice, beep beep". Avoid "toy-like" and "cute" for mechanical sounds: the "cute toy-like little car going beep beep" take was rejected as poor.
4. **Voice-like cues belong to voice-tts, not the SFX model.** Stable Audio's animal calls and cheers came out "a little mechanical". Character voices worked better: a voice designed with `voice design`, speaking short words with `voice speak --temperature 0.3` ("Help! Help!", "Yay!", "Bye-bye!"). Qwen3-TTS turns digital on very high pitches and stretched vowels ("wheee", "yaaay"), so keep lines short, in a normal range, and keep stretched sounds out of the reference sample too. The skill could route by the kind of cue: voice → voice-tts, everything else → the SFX model.
5. **Dense textures may need real recordings.** The house fire failed across several rounds of model takes: Stable Audio 3 Small and Medium, up to 48 steps, layered takes, and negative prompts. The user wanted "a roaring fire with bass and whooshing and dense crackling". The takes came out thin, or dominated by "whoosh", or full of artifacts. A 2 s cut from a CC0 Freesound recording was accepted at once ("Now those are great options"). The tool or skill should offer a **recording fallback**: search Freesound with the licence filter set to CC0, audition several excerpts, then finish the pick the same way. Check each sound's licence on its page. Of eight fire sounds checked, only two were CC0. The others were Attribution, NonCommercial or Sampling+. Freesound needs a login to download the original files. The HQ MP3 previews (`cdn.freesound.org/previews/.../<id>_<user>-hq.mp3`, about 190 kbps) download without one and were good enough at 22 kHz mono. Pixabay (no credit needed; no standalone redistribution) and the Sonniss GDC bundles (reported royalty-free with no attribution; licence text not read) are other options.
6. **Not every sound needs it.** Simple tonal cues (chimes, dings, a bell tap) from the synth generator were accepted as they were. Use the model for organic and real-world sounds: animals, vehicles, fire, water, crowds.

## The finishing step (already written)

Playbox's `tool/finish_sfx.py` (stdlib only) is the reference implementation to lift into the tool:

1. Convert to mono, 16-bit, 22,050 Hz first (macOS built-in): `afconvert -f WAVE -d LEI16@22050 -c 1 take.wav mono.wav`.
2. Trim the silence below −45 dB of peak at both ends, keeping 5 ms of pre-roll and 30 ms of tail.
3. Remove DC offset, then add a 4 ms fade-in and a 20 ms cosine fade-out. `--fade-out SECONDS` lengthens the fade-out; an excerpt cut from a longer recording needs about 0.5 s so it doesn't stop dead.
4. Optionally pitch up with `--pitch RATIO`, a linear-interpolation resample. The road dog is the bark at 1.35×.
5. Loudness-match the *active* RMS (20 ms windows within 40 dB of the loudest) to a reference WAV, under a soft `tanh` ceiling at 0.9 peak. Drive at most 2.2× past the gain that would just touch the peak.

The gain search must start from zero, so a take louder than its reference is turned down. The first version only searched upward and left a cheer 27% too loud; that was fixed in commit `6e8f832`. Real recordings have a high crest factor. A plain peak cap left the bark at about half the old cue's loudness, so the soft limiter is what makes them sit right in the mix. The bark ended at 0.232 active RMS against a 0.258 reference, and the horn at 0.263 against 0.263.

## Suggested tool shape

Mirror `~/Development/voice-tools`: a `pyproject.toml` with a console script, `src/<pkg>/cli.py`, installed with `uv tool install -e .`. Shell out to `mlx_audio.music.generate` with `subprocess` rather than importing mlx-audio, as `voice-tools/src/voice_tools/generate.py` does with `mlx_audio.tts.generate`.

- **`sfx takes`:** `--caption TEXT [--caption TEXT ...] --out DIR [--takes N] [--duration S] [--steps 24] [--seed S] [--play]`. It writes `DIR/take_1.wav`… plus `DIR/captions.txt`, recording which caption, seed and steps made each take. With one caption and N > 1, it varies the seed (point 2 above: the takes will sound alike). Prefer several captions.
- **`sfx play`:** `DIR [take ...]`. Plays takes in order with a short pause and a printed "▶ take N" line, using `afplay`.
- **`sfx finish`:** `TAKE --out OUT.wav [--reference REF.wav | --rms 0.25] [--start S --length S] [--pitch R] [--fade-out S] [--rate 22050] [--mono]`. `--start`/`--length` cut an excerpt from a longer recording. It wraps `afconvert` and the finishing steps above, and prints length, peak and active RMS against the reference.
- **Rules to copy from `voice`:** refuse to overwrite without `-f` (and check before loading a model), exit 0/1/2 for success/refusal/usage, accept full paths only, and play nothing unless `--play` is passed.
- **Provenance:** write a sidecar (`OUT.wav.json` or a line in a manifest) with the model, caption, seed, steps, duration, pitch and reference. Playbox currently keeps this in `tool/finish_sfx.py`'s docstring.

## Suggested skill (`sfx-generate` or similar)

The loop that worked with the user:

1. Ask what the sound is for and how long it should be.
2. Write three or four **different** captions.
3. Make one take each at 24 steps.
4. Play them all in order, then ask which one with a single question. Let the user discard takes and ask for replays.
   If two rounds of takes miss, stop prompting and offer CC0 recordings instead (point 5 above).
5. Finish the pick against the cue it replaces, or against a sibling cue for level.
6. Play the finished file once to confirm.
7. Only then write it into the project.

Never overwrite a project asset before the user approves it by ear.

## Open questions, all unconfirmed

- **Licence attribution.** The model is under the Stability AI Community License (last updated 5 July 2024). It is free for personal use, and for commercial use below US$1M in annual revenue, which also requires registering with Stability. You own the outputs. Section IV(a) requires "Powered by Stability AI", a copy of the licence and a NOTICE file when you distribute "the Materials or a Derivative Work, or a product that uses them". It is **unconfirmed** whether shipping only generated WAVs, with no model inside the app, triggers this. A one-line credit is cheap insurance. The text encoder also falls under the Gemma Terms of Use. Not legal advice.
- **Bigger models.** These were not tried:
  - `mlx-community/stable-audio-3-medium` (5.8 GB), which covers music and SFX.
  - `mlx-community/HunyuanVideo-Foley-XXL-mlx-8bit` (6.6 GB, 48 kHz) via `mlx_audio.v2a.generate`. It needs an input video, though a static frame might work (**unconfirmed**).
- **Determinism.** Re-running the same caption, seed and steps should give the same file, but this was never checked by hash.
- **Sandbox.** Like `voice-tts`, generation reads `~/.cache/huggingface`. A sandboxed agent may need it allowed.

## Pointers

- Playbox: `tool/finish_sfx.py` (finishing and provenance), `tool/generate_sfx.py` (the synth cues it replaces), and commits `bd1dd0a` (barks), `ffd3df4` (car horn), `6e8f832` (voiced cues) and `3604f79` (recorded fire) on branch `fire-station/rescue-loop`.
- The model card: https://huggingface.co/mlx-community/stable-audio-3-small-sfx
- The skill to mirror: `~/.claude/skills/voice-tts/SKILL.md`.
- The tool to mirror: `~/Development/voice-tools`.
