#!/usr/bin/env python3
"""Synthesize the six seamless looping ambient beds under `assets/audio/`.

Pure standard library (no numpy, sox or ffmpeg needed). Every bed is a 16 s
16-bit mono 22050 Hz WAV whose end flows into its start, so the native engine
can loop it with no click. Output is deterministic (fixed seeds).

Usage: tool/generate_ambient_beds.py [OUTDIR]   (default: assets/audio)
"""

from __future__ import annotations

import array
import math
import random
import sys
import wave
from pathlib import Path

RATE = 22050
SECONDS = 16
N = RATE * SECONDS
FADE = int(RATE * 1.5)
TARGET_RMS = 0.14
PEAK = 0.9


def noise(rng: random.Random, n: int) -> list[float]:
    return [rng.uniform(-1, 1) for _ in range(n)]


def lowpass(x: list[float], cutoff: float, passes: int = 2) -> list[float]:
    a = 1 - math.exp(-2 * math.pi * cutoff / RATE)
    for _ in range(passes):
        y, acc = [], 0.0
        for v in x:
            acc += a * (v - acc)
            y.append(acc)
        x = y
    return x


def highpass(x: list[float], cutoff: float) -> list[float]:
    low = lowpass(x, cutoff, 1)
    return [v - l for v, l in zip(x, low)]


def seamless(x: list[float]) -> list[float]:
    """Cross-fade into the signal's own continuation so the last sample flows into the first."""
    out = x[FADE:FADE + N]
    for i in range(FADE):
        w = i / FADE
        out[i] = out[i] * w + x[FADE + N + i] * (1 - w)
    return out


def breeze(rng: random.Random, cutoff: float, gust_period: int, depth: float) -> list[float]:
    raw = lowpass(noise(rng, N + 2 * FADE + FADE), cutoff, 3)
    peak = max(abs(v) for v in raw) or 1
    raw = [v / peak for v in raw]
    base = seamless(raw)
    return [
        v * (1 - depth + depth * (0.5 + 0.5 * math.sin(2 * math.pi * i * (SECONDS // gust_period) / N)))
        for i, v in enumerate(base)
    ]


def tone(freq: float, amp: float, wobble: float = 0.0, wobble_cycles: int = 2) -> list[float]:
    cycles = max(1, round(freq * SECONDS))
    f = cycles / SECONDS
    return [
        amp * math.sin(2 * math.pi * f * i / RATE)
        * (1 - wobble + wobble * (0.5 + 0.5 * math.sin(2 * math.pi * wobble_cycles * i / N)))
        for i in range(N)
    ]


def add(dst: list[float], src: list[float], at: int = 0, wrap: bool = True) -> None:
    for i, v in enumerate(src):
        j = at + i
        if j >= N:
            if not wrap:
                break
            j -= N
        dst[j] += v


def chirp(rng: random.Random, start_hz: float, end_hz: float, dur: float, amp: float) -> list[float]:
    n = int(dur * RATE)
    out, phase = [], 0.0
    for i in range(n):
        t = i / n
        phase += 2 * math.pi * (start_hz + (end_hz - start_hz) * t) / RATE
        env = math.sin(math.pi * t) ** 2
        out.append(amp * env * math.sin(phase))
    return out


def birds(rng: random.Random, count: int, amp: float) -> list[float]:
    out = [0.0] * N
    for _ in range(count):
        at = rng.randint(RATE * 2, N - RATE * 3)
        base = rng.uniform(2400, 3600)
        for k in range(rng.randint(2, 4)):
            c = chirp(rng, base, base * rng.uniform(1.1, 1.35), rng.uniform(0.06, 0.11), amp)
            add(out, c, at + int(k * 0.14 * RATE), wrap=False)
    return out


def bell(freq: float, dur: float, amp: float) -> list[float]:
    n = int(dur * RATE)
    return [
        amp * math.exp(-4.0 * i / n) * (
            math.sin(2 * math.pi * freq * i / RATE)
            + 0.35 * math.exp(-3 * i / n) * math.sin(2 * math.pi * freq * 2.76 * i / RATE)
            + 0.15 * math.sin(2 * math.pi * freq * 4.1 * i / RATE) * math.exp(-8 * i / n)
        ) * min(1.0, i / 60)
        for i in range(n)
    ]


def mix(*parts: list[float]) -> list[float]:
    return [sum(vals) for vals in zip(*parts)]


def scaled(x: list[float], k: float) -> list[float]:
    return [v * k for v in x]


def fire_station() -> list[float]:
    rng = random.Random(11)
    return mix(scaled(breeze(rng, 700, 8, 0.45), 0.9), birds(rng, 7, 0.07), tone(110, 0.04, 0.5))


def dig_site() -> list[float]:
    rng = random.Random(23)
    return mix(scaled(breeze(rng, 420, 4, 0.5), 1.0), scaled(breeze(rng, 1500, 8, 0.7), 0.18), tone(82.4, 0.05, 0.4))


def airplane_sky() -> list[float]:
    rng = random.Random(37)
    wind = highpass(breeze(rng, 2200, 8, 0.6), 300)
    pad = mix(tone(220, 0.07, 0.5, 2), tone(329.6, 0.05, 0.5, 3), tone(440, 0.035, 0.6, 2), tone(659.3, 0.02, 0.7, 4))
    return mix(scaled(wind, 0.6), pad)


def shape_sorter() -> list[float]:
    rng = random.Random(41)
    room = scaled(breeze(rng, 260, 16, 0.3), 0.5)
    return mix(room, tone(130.8, 0.09, 0.3, 1), tone(196.0, 0.06, 0.3, 2), tone(261.6, 0.03, 0.4, 3))


def move_and_go() -> list[float]:
    rng = random.Random(53)
    leaves = highpass(breeze(rng, 3500, 4, 0.8), 1500)
    return mix(scaled(breeze(rng, 600, 8, 0.5), 0.8), scaled(leaves, 0.12), tone(98.0, 0.05, 0.5), birds(rng, 3, 0.04))


def ocean_reef() -> list[float]:
    rng = random.Random(67)
    swell_low = scaled(breeze(rng, 320, 8, 0.55), 0.95)
    shimmer = scaled(highpass(breeze(rng, 1800, 4, 0.65), 420), 0.16)
    pad = mix(
        tone(174.6, 0.06, 0.45, 2),
        tone(261.6, 0.045, 0.5, 3),
        tone(349.2, 0.03, 0.55, 2),
    )
    out = mix(swell_low, shimmer, pad)
    # Soft distant bubbles/water chimes
    for sec, freq in ((3, 659.25), (9, 783.99), (13, 587.33)):
        add(out, bell(freq, 2.2, 0.05), sec * RATE)
    return out


def slime_lab() -> list[float]:
    rng = random.Random(79)
    room = scaled(breeze(rng, 280, 16, 0.35), 0.55)
    pad = mix(
        tone(196.0, 0.065, 0.4, 2),
        tone(293.7, 0.045, 0.45, 3),
        tone(392.0, 0.028, 0.5, 2),
    )
    out = mix(room, pad)
    for sec, freq in ((2, 783.99), (6, 659.25), (10, 880.0), (14, 587.33)):
        add(out, bell(freq, 1.8, 0.045), sec * RATE)
    return out


def train_yard() -> list[float]:
    rng = random.Random(89)
    meadow = scaled(breeze(rng, 580, 8, 0.45), 0.85)
    return mix(meadow, birds(rng, 5, 0.06), tone(130.8, 0.045, 0.4, 2))


def bug_garden() -> list[float]:
    rng = random.Random(97)
    breeze_soft = scaled(breeze(rng, 520, 8, 0.45), 0.80)
    leaves = scaled(highpass(breeze(rng, 2800, 4, 0.65), 1100), 0.10)
    return mix(breeze_soft, leaves, birds(rng, 6, 0.065), tone(146.8, 0.04, 0.45, 2))


def wind_down() -> list[float]:
    melody = [(523.25, 0), (659.25, 2), (783.99, 4), (659.25, 6),
              (587.33, 8), (523.25, 10), (440.0, 12), (392.0, 14)]
    out = [0.0] * N
    for freq, sec in melody:
        add(out, bell(freq, 3.4, 0.3), sec * RATE)
    pad = mix(tone(130.8, 0.05, 0.4, 1), tone(196.0, 0.035, 0.4, 1))
    return mix(out, pad)


BEDS = {
    "ambient_fire_station": fire_station,
    "ambient_dig_site": dig_site,
    "ambient_airplane_sky": airplane_sky,
    "ambient_shape_sorter": shape_sorter,
    "ambient_move_and_go": move_and_go,
    "ambient_ocean_reef": ocean_reef,
    "ambient_slime_lab": slime_lab,
    "ambient_train_yard": train_yard,
    "ambient_bug_garden": bug_garden,
    "ambient_wind_down": wind_down,
}


def finalize(x: list[float]) -> list[float]:
    mean = sum(x) / len(x)
    x = [v - mean for v in x]
    rms = math.sqrt(sum(v * v for v in x) / len(x))
    x = [v * TARGET_RMS / rms for v in x]
    peak = max(abs(v) for v in x)
    if peak > PEAK:
        x = [v * PEAK / peak for v in x]
    return x


def write(path: Path, x: list[float]) -> None:
    with wave.open(str(path), "wb") as o:
        o.setnchannels(1)
        o.setsampwidth(2)
        o.setframerate(RATE)
        o.writeframes(array.array("h", [int(v * 32767) for v in x]).tobytes())


def main() -> None:
    out = Path(sys.argv[1] if len(sys.argv) > 1 else "assets/audio")
    for name, build in BEDS.items():
        samples = finalize(build())
        assert len(samples) == N, (name, len(samples))
        write(out / f"{name}.wav", samples)
        edge = abs(samples[0] - samples[-1])
        print(f"{name}.wav  {SECONDS}s  loop-edge step {edge:.4f}")


if __name__ == "__main__":
    main()
