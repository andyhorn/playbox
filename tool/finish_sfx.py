#!/usr/bin/env python3
"""Finish a model-generated sound effect for `assets/audio/`.

Trims the silence at both ends, adds short fades, optionally pitches the sound
up, and matches the loudness of its active part to a reference cue under the
same soft tanh ceiling `tool/generate_sfx.py` uses. Pure standard library.

The input must already be mono 16-bit 22050 Hz, which macOS converts with:
  afconvert -f WAVE -d LEI16@22050 -c 1 raw.wav mono.wav

Usage:
  tool/finish_sfx.py MONO.wav REFERENCE.wav OUT.wav [--pitch RATIO] [--fade-out SECONDS]

Model-generated cues, made on this Mac with mlx-audio 0.6.10 and
`mlx-community/stable-audio-3-small-sfx` (Stability AI Community License):

  mlx_audio.music.generate --model mlx-community/stable-audio-3-small-sfx \\
    --caption CAPTION --duration 2 --seed SEED --output raw.wav

  dog_bark       seed 1, reference: the synthesized dog_bark it replaced
                 (git show 9a1b955:assets/audio/dog_bark.wav)
                 "A single friendly medium-sized dog barking twice, woof woof,
                 close up, clean recording, no background noise"
  road_dog_bark  the dog_bark take with --pitch 1.35
  car_horn       seed 1, --steps 24, reference: the synthesized car_horn
                 it replaced (git show bd1dd0a:assets/audio/car_horn.wav)
                 "A small friendly car horn honking twice, beep beep, close
                 up, clean recording, no background noise"

The default 8 steps can sound buzzy; 24 steps sounded clearly better.

Voice-made cues, spoken with the voice-tts skill (`voice speak`, Qwen3-TTS on
this Mac) at --temperature 0.3 in voices designed with `voice design` and kept
in ~/Voices/, then finished here. References are the cues they replaced, from
git show ffd3df4:assets/audio/<file>.

  bear_cub_voice    bear_cub, "Help! Help!", reference bear_cub_voice.wav
  bear_cub_goodbye  bear_cub, "Bye-bye!", reference bear_cub_voice.wav
  bear_cub_cheer    bear_cub, "Yay!", reference rescuee_cheer.wav
  kitten_cheer      small_creature_v2, "Yay!", reference rescuee_cheer.wav

  bear_cub: "A tiny, cheerful cartoon bear cub character for a toddler's
  picture-book app. Very young, small and high, soft and a little husky,
  warm, giggly and sweet. Clearly a cute little animal character, not a human
  child. Clean studio recording."
  small_creature_v2: "A small, gentle, generic little creature character for a
  toddler's picture-book app, like a little woodland animal or kitten. Light,
  bright and friendly, a little higher than a child but not squeaky, natural
  and warm. Not a human child and not a specific animal. Clean studio
  recording."

The voices turn digital on very high pitches and stretched vowels ("wheee",
"yaaay"), so keep lines short and in a normal speaking range.

Recorded cues, cut from CC0 (public domain) recordings on freesound.org,
converted to mono 22050 Hz, then finished here:

  fire_crackle  2.0 s from 3.0 s into "Roaring House Fire Wall Fall In.wav"
                by 7778 (https://freesound.org/people/7778/sounds/196619/),
                from the site's HQ MP3 preview (afinfo: 191515 bits per
                second), --fade-out 0.5, reference: the synthesized
                fire_crackle it replaced
                (git show 6e8f832:assets/audio/fire_crackle.wav)

For one caption, different seeds mostly move the second bark later, so vary
the caption to get a different sound.
"""

from __future__ import annotations

import argparse
import array
import math
import sys
import wave

RATE = 22050
PEAK = 0.9
MAX_DRIVE = 2.2
FADE_IN_S = 0.004
FADE_OUT_S = 0.02
WINDOW_S = 0.02


def read(path: str) -> list[float]:
    with wave.open(path) as w:
        if (w.getnchannels(), w.getsampwidth(), w.getframerate()) != (1, 2, RATE):
            sys.exit(f"{path}: expected mono 16-bit {RATE} Hz (see afconvert above)")
        samples = array.array("h", w.readframes(w.getnframes()))
    return [v / 32768 for v in samples]


def write(path: str, x: list[float]) -> None:
    samples = array.array("h", (int(round(max(-1.0, min(1.0, v)) * 32767)) for v in x))
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(samples.tobytes())


def active_rms(x: list[float], floor_db: float = -40) -> float:
    """RMS over the 20 ms windows within `floor_db` of the loudest window."""
    n = int(WINDOW_S * RATE)
    windows = [x[i : i + n] for i in range(0, len(x) - n, n)]
    levels = [math.sqrt(sum(v * v for v in w) / n) for w in windows]
    floor = max(levels) * 10 ** (floor_db / 20)
    kept = [level for level in levels if level > floor]
    return math.sqrt(sum(level * level for level in kept) / len(kept))


def trim(x: list[float], floor_db: float = -45) -> list[float]:
    threshold = max(abs(v) for v in x) * 10 ** (floor_db / 20)
    loud = [i for i, v in enumerate(x) if abs(v) > threshold]
    start = max(0, loud[0] - int(0.005 * RATE))
    end = min(len(x), loud[-1] + int(0.03 * RATE))
    return x[start:end]


def pitch_up(x: list[float], ratio: float) -> list[float]:
    """Plays `x` back `ratio` times faster, raising its pitch."""
    out = []
    for i in range(int(len(x) / ratio)):
        position = i * ratio
        j = int(position)
        frac = position - j
        following = x[j + 1] if j + 1 < len(x) else 0.0
        out.append(x[j] * (1 - frac) + following * frac)
    return out


def fade(x: list[float], fade_out_s: float = FADE_OUT_S) -> list[float]:
    fade_in = int(FADE_IN_S * RATE)
    fade_out = min(int(fade_out_s * RATE), len(x) // 4)
    for i in range(fade_in):
        x[i] *= i / fade_in
    for i in range(fade_out):
        x[-1 - i] *= 0.5 - 0.5 * math.cos(math.pi * i / fade_out)
    return x


def match_loudness(x: list[float], target: float) -> list[float]:
    """Reaches `target` active RMS under a soft ceiling at PEAK, driving at most
    MAX_DRIVE times past the gain that would just touch PEAK."""

    def limited(gain: float) -> list[float]:
        return [PEAK * math.tanh(gain * v / PEAK) for v in x]

    low = 0.0
    high = PEAK / max(abs(v) for v in x) * MAX_DRIVE
    if active_rms(limited(high)) <= target:
        return limited(high)
    for _ in range(24):
        middle = (low + high) / 2
        if active_rms(limited(middle)) < target:
            low = middle
        else:
            high = middle
    return limited(high)


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    parser.add_argument("mono")
    parser.add_argument("reference")
    parser.add_argument("out")
    parser.add_argument("--pitch", type=float, default=1.0)
    parser.add_argument("--fade-out", type=float, default=FADE_OUT_S)
    args = parser.parse_args()

    x = trim(read(args.mono))
    mean = sum(x) / len(x)
    x = [v - mean for v in x]
    if args.pitch != 1.0:
        x = pitch_up(x, args.pitch)
    target = active_rms(read(args.reference))
    x = match_loudness(fade(x, args.fade_out), target)
    write(args.out, x)
    print(
        f"{args.out}: {len(x) / RATE:.2f}s peak {max(abs(v) for v in x):.2f} "
        f"active rms {active_rms(x):.3f} (reference {target:.3f})"
    )
    return 0


if __name__ == "__main__":
    sys.exit(main())
