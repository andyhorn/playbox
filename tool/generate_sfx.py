#!/usr/bin/env python3
"""Synthesize the warm acoustic/Foley sound effects under `assets/audio/`.

Pure standard library (no numpy, sox or ffmpeg needed). Output is
deterministic (fixed per-cue seeds), 16-bit mono 22050 Hz. Each cue has a fixed
frame count and target RMS so controller timing and the mix against spoken voice
and ambient beds stay stable. A cue that reaches under 85% of its target RMS is
reported on stderr and the script exits 1.

The four Move & Go voice prompts (`move_go_left`, `move_go_right`,
`move_jump_up`, `move_duck_down`), the `voice_*` clips, the `ambient_*` beds,
the 44.1 kHz `activity_*` cues and the recorded `fire_truck_siren` (see
`assets_src/audio/README.md`) are never generated here.

Usage:
  tool/generate_sfx.py [--out DIR] [CUE ...]   (default: every cue, assets/audio)
  tool/generate_sfx.py --list
"""

from __future__ import annotations

import argparse
import array
import math
import random
import sys
import wave
from pathlib import Path
from typing import Callable

RATE = 22050
PEAK = 0.9
MAX_DRIVE = 2.2
FADE_IN_S = 0.004
FADE_OUT_S = 0.02

Signal = list[float]


def silence(seconds: float) -> Signal:
    return [0.0] * int(seconds * RATE)


def add(dst: Signal, src: Signal, start: float = 0.0, gain: float = 1.0) -> None:
    offset = int(start * RATE)
    for i, v in enumerate(src):
        j = offset + i
        if j >= len(dst):
            break
        dst[j] += v * gain


def lowpass(x: Signal, cutoff: float, passes: int = 1) -> Signal:
    a = 1 - math.exp(-2 * math.pi * cutoff / RATE)
    for _ in range(passes):
        y, acc = [], 0.0
        for v in x:
            acc += a * (v - acc)
            y.append(acc)
        x = y
    return x


def highpass(x: Signal, cutoff: float) -> Signal:
    return [v - l for v, l in zip(x, lowpass(x, cutoff))]


def bandpass(x: Signal, low: float, high: float) -> Signal:
    return lowpass(highpass(x, low), high, 2)


def noise(rng: random.Random, seconds: float) -> Signal:
    return [rng.uniform(-1, 1) for _ in range(int(seconds * RATE))]


def swell(n: int, attack: float, tau: float) -> Signal:
    """Smooth rise over `attack` seconds, then exponential decay."""
    out = []
    for i in range(n):
        t = i / RATE
        rise = math.sin(min(1.0, t / attack) * math.pi / 2) ** 2 if attack else 1.0
        out.append(rise * math.exp(-t / tau))
    return out


def shape(x: Signal, env: Signal) -> Signal:
    return [v * e for v, e in zip(x, env)]


MARIMBA = ((1.0, 1.0, 1.0), (3.9, 0.28, 0.35), (9.0, 0.06, 0.15))
CELESTA = ((1.0, 1.0, 1.0), (2.01, 0.38, 0.6), (2.76, 0.18, 0.4), (5.4, 0.05, 0.2))
WOOD = ((1.0, 1.0, 1.0), (2.4, 0.5, 0.5), (4.1, 0.25, 0.3), (6.7, 0.1, 0.2))


def tone(
    freq: float,
    seconds: float,
    partials=MARIMBA,
    tau: float = 0.12,
    attack: float = 0.003,
) -> Signal:
    n = int(seconds * RATE)
    out = [0.0] * n
    for ratio, amp, tau_scale in partials:
        f = freq * ratio
        if f > RATE * 0.45:
            continue
        env = swell(n, attack, tau * tau_scale)
        w = 2 * math.pi * f / RATE
        for i in range(n):
            out[i] += amp * env[i] * math.sin(w * i)
    return out


def glide(f0: float, f1: float, seconds: float, harmonics: float = 0.0) -> Signal:
    n = int(seconds * RATE)
    phase, out = 0.0, []
    for i in range(n):
        u = i / max(1, n - 1)
        phase += 2 * math.pi * (f0 + (f1 - f0) * u) / RATE
        out.append(math.sin(phase) + harmonics * math.sin(2 * phase))
    return out


def formant_voice(
    seconds: float,
    f0: Callable[[float], float],
    formants: Callable[[float], tuple[float, float]],
    breath: float,
    rng: random.Random,
    q: float = 6.0,
) -> Signal:
    """Glottal-ish saw source through two sweeping resonators (Chamberlin SVF)."""
    n = int(seconds * RATE)
    phase = 0.0
    low1 = band1 = low2 = band2 = 0.0
    damp = 1.0 / q
    out = []
    for i in range(n):
        u = i / max(1, n - 1)
        phase = (phase + f0(u) / RATE) % 1.0
        src = (2 * phase - 1) + breath * rng.uniform(-1, 1)
        fa, fb = formants(u)
        ka = 2 * math.sin(math.pi * fa / RATE)
        kb = 2 * math.sin(math.pi * fb / RATE)
        low1 += ka * band1
        band1 += ka * (src - low1 - damp * band1)
        low2 += kb * band2
        band2 += kb * (src - low2 - damp * band2)
        out.append(band1 + 0.6 * band2)
    return out


def pop(freq: float, seconds: float, drop: float = 0.5, tau: float = 0.035) -> Signal:
    n = int(seconds * RATE)
    phase, out = 0.0, []
    for i in range(n):
        t = i / RATE
        f = freq * (drop + (1 - drop) * math.exp(-t / 0.02))
        phase += 2 * math.pi * f / RATE
        out.append(math.sin(phase) * math.exp(-t / tau))
    return out


def thud(freq: float, seconds: float, rng: random.Random) -> Signal:
    body = pop(freq, seconds, drop=0.6, tau=0.06)
    click = shape(lowpass(noise(rng, seconds), 900), swell(int(seconds * RATE), 0.001, 0.008))
    return [b + 0.4 * c for b, c in zip(body, click)]


def knock(freq: float, seconds: float = 0.09) -> Signal:
    return tone(freq, seconds, WOOD, tau=0.03, attack=0.001)


def beep(freq: float, seconds: float) -> Signal:
    n = int(seconds * RATE)
    out = []
    for i in range(n):
        u = i / n
        env = math.sin(math.pi * u) ** 1.5
        w = 2 * math.pi * freq * i / RATE
        out.append(env * (math.sin(w) + 0.25 * math.sin(2 * w)))
    return out


def cue_ocean_reef_entry(rng):
    out = silence(0.60)
    splash = shape(bandpass(noise(rng, 0.34), 350, 1800), swell(int(0.34 * RATE), 0.03, 0.09))
    add(out, splash, 0.0, 0.55)
    for k, freq in enumerate((523, 659, 784, 1047)):
        add(out, tone(freq, 0.34, CELESTA, tau=0.11), 0.06 + 0.07 * k, 0.72)
    add(out, glide(340, 820, 0.14), 0.04, 0.35)
    return out


def cue_ocean_bubble_pop(rng):
    out = silence(0.16)
    bloop = shape(glide(380, 1180, 0.12), swell(int(0.12 * RATE), 0.008, 0.04))
    add(out, bloop, 0.0, 0.95)
    add(out, pop(920, 0.07, drop=0.65, tau=0.022), 0.055, 0.65)
    return out


def cue_ocean_slime_squish(rng):
    out = silence(0.28)
    wobble = shape(glide(210, 560, 0.14, harmonics=0.3), swell(int(0.14 * RATE), 0.015, 0.055))
    squish = shape(glide(540, 240, 0.15, harmonics=0.25), swell(int(0.15 * RATE), 0.01, 0.06))
    goo = shape(bandpass(noise(rng, 0.22), 450, 1400), swell(int(0.22 * RATE), 0.02, 0.06))
    add(out, wobble, 0.0, 0.8)
    add(out, squish, 0.10, 0.75)
    add(out, goo, 0.02, 0.45)
    return out


def cue_ocean_reveal_splash(rng):
    out = silence(0.42)
    splash = shape(bandpass(noise(rng, 0.26), 400, 2200), swell(int(0.26 * RATE), 0.015, 0.07))
    add(out, splash, 0.0, 0.55)
    add(out, shape(glide(320, 960, 0.14), swell(int(0.14 * RATE), 0.01, 0.045)), 0.0, 0.65)
    add(out, tone(659, 0.28, MARIMBA, tau=0.09), 0.08, 0.85)
    add(out, tone(988, 0.26, MARIMBA, tau=0.09), 0.15, 0.8)
    return out


def cue_ocean_puffer_boing(rng):
    out = silence(0.38)
    n = int(0.34 * RATE)
    phase, boing = 0.0, []
    for i in range(n):
        t = i / RATE
        f = 240 + 210 * math.exp(-t / 0.12) + 55 * math.sin(2 * math.pi * 16 * t) * math.exp(-t / 0.16)
        phase += 2 * math.pi * f / RATE
        env = min(1.0, t / 0.012) * math.exp(-t / 0.14)
        boing.append(env * (math.sin(phase) + 0.22 * math.sin(2 * phase)))
    add(out, boing, 0.0, 0.95)
    add(out, pop(720, 0.09, drop=0.7, tau=0.03), 0.0, 0.45)
    return out


def cue_ocean_crab_snap(rng):
    out = silence(0.26)
    add(out, knock(980, 0.08), 0.0, 0.95)
    add(out, knock(1240, 0.09), 0.10, 1.0)
    return out


def cue_ocean_whale_song(rng):
    out = silence(0.95)
    n = int(0.88 * RATE)
    phase, call = 0.0, []
    for i in range(n):
        u = i / max(1, n - 1)
        # Warm friendly ascending-then-gentle-descending melodic hum
        f = 220 + 165 * math.sin(math.pi * (u ** 0.85)) + 14 * math.sin(2 * math.pi * 5 * u)
        phase += 2 * math.pi * f / RATE
        env = (math.sin(math.pi * u) ** 1.2)
        call.append(env * (math.sin(phase) + 0.28 * math.sin(2 * phase) + 0.08 * math.sin(3 * phase)))
    add(out, call, 0.03, 0.9)
    add(out, tone(523, 0.45, CELESTA, tau=0.18), 0.30, 0.25)
    return out


def cue_ocean_spot_rustle(rng):
    out = silence(0.26)
    swish = shape(bandpass(noise(rng, 0.22), 280, 1300), swell(int(0.22 * RATE), 0.03, 0.06))
    add(out, swish, 0.0, 0.85)
    add(out, shape(glide(420, 760, 0.09), swell(int(0.09 * RATE), 0.008, 0.03)), 0.09, 0.5)
    return out


def cue_slime_lab_entry(rng):
    out = silence(0.56)
    add(out, shape(glide(220, 620, 0.16, harmonics=0.25), swell(int(0.16 * RATE), 0.015, 0.06)), 0.0, 0.85)
    add(out, pop(780, 0.12, drop=0.6, tau=0.03), 0.12, 0.7)
    for k, freq in enumerate((587, 784, 1047)):
        add(out, tone(freq, 0.28, CELESTA, tau=0.09), 0.16 + 0.08 * k, 0.72)
    return out


def cue_slime_squish(rng):
    out = silence(0.28)
    up = shape(glide(180, 520, 0.13, harmonics=0.35), swell(int(0.13 * RATE), 0.015, 0.05))
    down = shape(glide(500, 210, 0.15, harmonics=0.3), swell(int(0.15 * RATE), 0.01, 0.055))
    goo = shape(bandpass(noise(rng, 0.22), 380, 1300), swell(int(0.22 * RATE), 0.02, 0.06))
    add(out, up, 0.0, 0.85)
    add(out, down, 0.09, 0.8)
    add(out, goo, 0.02, 0.48)
    return out


def cue_slime_bubble_pop(rng):
    out = silence(0.16)
    add(out, shape(glide(420, 1320, 0.11), swell(int(0.11 * RATE), 0.006, 0.036)), 0.0, 0.95)
    add(out, pop(1050, 0.07, drop=0.62, tau=0.022), 0.05, 0.7)
    return out


def cue_slime_treasure_pop(rng):
    out = silence(0.46)
    add(out, pop(640, 0.12, drop=0.55, tau=0.032), 0.0, 0.85)
    for k, freq in enumerate((659, 880, 1175, 1319)):
        add(out, tone(freq, 0.30, CELESTA, tau=0.10), 0.06 + 0.065 * k, 0.75)
    return out


def cue_slime_color_splash(rng):
    out = silence(0.32)
    splat = shape(bandpass(noise(rng, 0.24), 450, 1900), swell(int(0.24 * RATE), 0.015, 0.065))
    add(out, splat, 0.0, 0.7)
    add(out, shape(glide(280, 740, 0.15, harmonics=0.2), swell(int(0.15 * RATE), 0.012, 0.05)), 0.02, 0.8)
    add(out, tone(784, 0.20, MARIMBA, tau=0.06), 0.10, 0.55)
    return out


def cue_train_yard_entry(rng):
    out = silence(0.68)
    # Warm wooden two-tone train whistle chord (F4 + A4 + C5)
    for f0, f1, start, dur in ((523, 535, 0.02, 0.24), (440, 448, 0.02, 0.24), (523, 515, 0.30, 0.34), (440, 434, 0.30, 0.34)):
        n = int(dur * RATE)
        sig = shape(glide(f0, f1, dur, harmonics=0.18), swell(n, 0.025, dur * 0.65))
        add(out, sig, start, 0.55)
    breath = shape(bandpass(noise(rng, 0.56), 600, 1800), swell(int(0.56 * RATE), 0.04, 0.18))
    add(out, breath, 0.02, 0.16)
    return out


def cue_train_whistle(rng):
    out = silence(0.62)
    for start, dur in ((0.02, 0.22), (0.28, 0.31)):
        n = int(dur * RATE)
        for freq, gain in ((587.3, 0.55), (740.0, 0.42), (880.0, 0.30)):
            sig = shape(glide(freq, freq * 1.015, dur, harmonics=0.14), swell(n, 0.02, dur * 0.7))
            add(out, sig, start, gain)
    breath = shape(bandpass(noise(rng, 0.55), 700, 2000), swell(int(0.55 * RATE), 0.03, 0.18))
    add(out, breath, 0.02, 0.15)
    return out


def cue_train_bell(rng):
    out = silence(0.52)
    add(out, tone(1175, 0.32, CELESTA, tau=0.12), 0.0, 0.95)
    add(out, tone(1175, 0.34, CELESTA, tau=0.13), 0.18, 0.90)
    return out


def cue_train_chug(rng):
    out = silence(0.24)
    puff = shape(bandpass(noise(rng, 0.18), 320, 1400), swell(int(0.18 * RATE), 0.015, 0.055))
    add(out, puff, 0.0, 0.9)
    add(out, thud(160, 0.12, rng), 0.0, 0.55)
    return out


def cue_train_animal_hop(rng):
    out = silence(0.36)
    add(out, shape(glide(360, 820, 0.12), swell(int(0.12 * RATE), 0.01, 0.04)), 0.0, 0.7)
    add(out, tone(659, 0.24, MARIMBA, tau=0.08), 0.06, 0.85)
    add(out, tone(988, 0.24, MARIMBA, tau=0.08), 0.14, 0.85)
    return out


def cue_bug_garden_entry(rng):
    out = silence(0.56)
    for k, freq in enumerate((523, 659, 784, 1047)):
        add(out, tone(freq, 0.28, MARIMBA, tau=0.09), 0.04 + 0.075 * k, 0.78)
    add(out, pop(860, 0.10, drop=0.6, tau=0.03), 0.0, 0.55)
    return out


def cue_bug_splat_pop(rng):
    out = silence(0.22)
    add(out, pop(760, 0.10, drop=0.52, tau=0.028), 0.0, 0.95)
    squish = shape(glide(260, 590, 0.12, harmonics=0.28), swell(int(0.12 * RATE), 0.008, 0.04))
    add(out, squish, 0.02, 0.72)
    splat = shape(bandpass(noise(rng, 0.14), 500, 1900), swell(int(0.14 * RATE), 0.01, 0.04))
    add(out, splat, 0.01, 0.45)
    return out


def cue_bug_shell_bonk(rng):
    out = silence(0.24)
    add(out, knock(620, 0.10), 0.0, 0.95)
    add(out, shape(glide(290, 480, 0.15), swell(int(0.15 * RATE), 0.008, 0.055)), 0.02, 0.75)
    return out


def cue_bug_flutter_chime(rng):
    out = silence(0.44)
    for k, freq in enumerate((880, 1047, 1319, 1568)):
        add(out, tone(freq, 0.28, CELESTA, tau=0.10), 0.055 * k, 0.72)
    return out


def cue_bug_leaf_shake(rng):
    out = silence(0.28)
    rustle = shape(bandpass(noise(rng, 0.24), 700, 2600), swell(int(0.24 * RATE), 0.02, 0.065))
    add(out, rustle, 0.0, 0.85)
    add(out, pop(640, 0.08, drop=0.65, tau=0.025), 0.10, 0.55)
    return out


def cue_bug_power_up_explosion(rng):
    out = silence(0.55)
    add(out, thud(120, 0.35, rng), 0.0, 1.0)
    boom = shape(
        bandpass(noise(rng, 0.35), 300, 2400),
        swell(int(0.35 * RATE), 0.01, 0.09),
    )
    add(out, boom, 0.0, 0.85)
    add(out, pop(420, 0.12, drop=0.5, tau=0.03), 0.0, 0.9)
    for k, freq in enumerate((784, 1047, 1319)):
        add(out, tone(freq, 0.3, CELESTA, tau=0.10), 0.12 + 0.06 * k, 0.6)
    return out


def cue_shape_hint_pop(rng):
    return pop(540, 0.18)


def cue_shape_bounce_back(rng):
    out = silence(0.28)
    add(out, tone(330, 0.2, MARIMBA, tau=0.07), 0.0)
    add(out, tone(247, 0.2, MARIMBA, tau=0.08), 0.09, 0.9)
    return out


def cue_shape_snap_chime(rng):
    out = silence(0.42)
    add(out, tone(784, 0.42, MARIMBA, tau=0.1))
    add(out, tone(1175, 0.3, MARIMBA, tau=0.08), 0.07, 0.6)
    return out


def cue_move_gentle_wiggle(rng):
    out = silence(0.26)
    add(out, tone(440, 0.14, MARIMBA, tau=0.05))
    add(out, tone(523, 0.18, MARIMBA, tau=0.06), 0.07, 0.9)
    return out


def cue_move_step_reward(rng):
    out = silence(0.48)
    for k, freq in enumerate((523, 659, 784)):
        add(out, tone(freq, 0.4, MARIMBA, tau=0.1), 0.07 * k)
    add(out, tone(1568, 0.3, CELESTA, tau=0.08), 0.14, 0.35)
    return out


def cue_celebration_fanfare(rng):
    out = silence(0.85)
    for k, freq in enumerate((523, 659, 784, 1047)):
        add(out, tone(freq, 0.6, MARIMBA, tau=0.13), 0.1 * k)
    for freq in (523, 659, 784, 1047):
        add(out, tone(freq, 0.5, CELESTA, tau=0.16), 0.4, 0.45)
    return out


def cue_rainbow_ring_chime(rng):
    out = silence(0.64)
    for k, freq in enumerate((523, 587, 659, 784, 880)):
        add(out, tone(freq, 0.45, CELESTA, tau=0.1), 0.06 * k, 0.7)
    add(out, tone(880, 0.4, CELESTA, tau=0.16), 0.3)
    return out


def cue_sky_star_chime(rng):
    out = silence(0.55)
    add(out, tone(1319, 0.55, CELESTA, tau=0.14))
    add(out, tone(1568, 0.4, CELESTA, tau=0.1), 0.12, 0.6)
    return out


def cue_cloud_puff(rng):
    air = bandpass(noise(rng, 0.34), 250, 1400)
    return shape(air, swell(len(air), 0.07, 0.09))


def cue_airplane_barrel_roll(rng):
    seconds = 0.56
    count = int(seconds * RATE)
    air = noise(rng, seconds)
    low, high = lowpass(air, 400, 2), lowpass(air, 1500, 2)
    mix = []
    for i in range(count):
        u = i / count
        sweep = math.sin(math.pi * u)
        mix.append(low[i] * (1 - sweep) + high[i] * sweep)
    whoosh = shape(mix, [math.sin(math.pi * i / count) ** 1.2 for i in range(count)])
    tonal = glide(330, 520, seconds / 2) + glide(520, 330, seconds / 2)
    tonal = shape(tonal, [math.sin(math.pi * i / len(tonal)) for i in range(len(tonal))])
    return [w * 1.5 + t * 0.25 for w, t in zip(whoosh, tonal)]


def cue_airplane_sky_entry(rng):
    out = silence(0.65)
    for k, freq in enumerate((392, 523, 659)):
        add(out, tone(freq, 0.5, CELESTA, tau=0.13), 0.11 * k, 0.8)
    air = shape(bandpass(noise(rng, 0.65), 300, 1800), swell(int(0.65 * RATE), 0.25, 0.25))
    add(out, air, 0.0, 0.5)
    return out


def cue_fire_station_entry(rng):
    out = silence(0.58)
    add(out, tone(659, 0.5, CELESTA, tau=0.16))
    add(out, tone(523, 0.38, CELESTA, tau=0.16), 0.22, 0.9)
    return out


def cue_water_spray(rng):
    seconds = 0.55
    hiss = bandpass(noise(rng, seconds), 700, 3200)
    flutter = lowpass(noise(rng, seconds), 30, 2)
    peak = max(abs(v) for v in flutter) or 1.0
    env = swell(len(hiss), 0.05, 0.3)
    spray = [h * e * (0.7 + 0.5 * f / peak) for h, e, f in zip(hiss, env, flutter)]
    for _ in range(5):
        start = rng.uniform(0.05, 0.4)
        add(spray, shape(glide(900, 1400, 0.04), swell(int(0.04 * RATE), 0.004, 0.015)), start, 0.35)
    return spray


def cue_fire_out(rng):
    seconds = 0.6
    count = int(seconds * RATE)
    hiss = shape(bandpass(noise(rng, seconds), 1800, 5000), swell(count, 0.01, 0.07))
    out = [v * 0.8 for v in hiss]
    add(out, tone(659, 0.4, CELESTA, tau=0.14), 0.1, 0.7)
    add(out, tone(880, 0.45, CELESTA, tau=0.16), 0.22, 0.8)
    return out


def cue_fire_big_hit(rng):
    seconds = 0.4
    count = int(seconds * RATE)
    out = thud(120, seconds, rng)
    splash = shape(lowpass(noise(rng, seconds), 2200), swell(count, 0.005, 0.09))
    add(out, splash, 0.0, 0.7)
    add(out, knock(330, 0.15), 0.02, 0.5)
    return out


def cue_excavator_scoop(rng):
    out = silence(0.42)
    scrape = shape(bandpass(noise(rng, 0.28), 450, 1300), swell(int(0.28 * RATE), 0.16, 0.12))
    add(out, scrape, 0.0, 1.0)
    add(out, thud(95, 0.14, rng), 0.27, 1.2)
    return out


def cue_dump_truck_load(rng):
    out = silence(0.28)
    for _ in range(14):
        start = rng.uniform(0.0, 0.2)
        grain = shape(lowpass(noise(rng, 0.03), 1800), swell(int(0.03 * RATE), 0.002, 0.01))
        add(out, grain, start, rng.uniform(0.3, 0.8))
    add(out, thud(85, 0.14, rng), 0.12, 0.9)
    return out


def cue_dump_truck_rumble(rng):
    seconds = 0.5
    count = int(seconds * RATE)
    base = lowpass(noise(rng, seconds), 130, 3)
    body = [
        math.sin(2 * math.pi * 55 * i / RATE) + 0.6 * math.sin(2 * math.pi * 82 * i / RATE)
        for i in range(count)
    ]
    wobble = [0.75 + 0.25 * math.sin(2 * math.pi * 13 * i / RATE) for i in range(count)]
    env = [math.sin(math.pi * i / count) ** 0.8 for i in range(count)]
    return [(b * 6 + s * 0.5) * w * e for b, s, w, e in zip(base, body, wobble, env)]


def cue_crane_stack(rng):
    out = silence(0.28)
    add(out, knock(430))
    add(out, knock(360), 0.11, 0.85)
    return out


def cue_block_knock(rng):
    out = silence(0.32)
    for start, freq, gain in ((0.0, 420, 1.0), (0.05, 330, 0.8), (0.11, 470, 0.6), (0.17, 380, 0.45), (0.26, 340, 0.3)):
        add(out, knock(freq), start, gain)
    return out


def cue_traffic_cone_beep(rng):
    out = silence(0.32)
    add(out, beep(740, 0.11))
    add(out, beep(880, 0.11), 0.15)
    return out


def cue_dig_site_entry(rng):
    out = silence(0.56)
    add(out, thud(110, 0.16, rng), 0.0, 1.1)
    add(out, tone(262, 0.4, MARIMBA, tau=0.12), 0.1, 0.9)
    add(out, tone(392, 0.34, MARIMBA, tau=0.12), 0.24, 0.9)
    return out


def cue_shape_sorter_entry(rng):
    out = silence(0.58)
    for k, freq in enumerate((523, 659, 784)):
        add(out, tone(freq, 0.45, MARIMBA, tau=0.12), 0.1 * k)
    return out


def cue_move_and_go_entry(rng):
    out = silence(0.60)
    for start, freq in ((0.0, 587), (0.12, 587), (0.24, 880)):
        add(out, tone(freq, 0.4, MARIMBA, tau=0.09), start)
    add(out, tone(1175, 0.3, CELESTA, tau=0.1), 0.24, 0.35)
    return out


def cue_color_sort_entry(rng):
    out = silence(0.58)
    for k, freq in enumerate((440, 554, 659, 880)):
        add(out, tone(freq, 0.42, MARIMBA, tau=0.12), 0.09 * k)
    return out


def cue_coloring_entry(rng):
    out = silence(0.58)
    for k, freq in enumerate((523, 659, 784, 1046)):
        add(out, tone(freq, 0.32, CELESTA, tau=0.11), 0.075 * k, 0.7)
        add(out, tone(freq * 0.5, 0.25, MARIMBA, tau=0.08), 0.075 * k, 0.4)
    return out


def cue_crayon_pick(rng):
    out = silence(0.18)
    add(out, tone(660, 0.14, WOOD, tau=0.045), 0.0, 0.8)
    add(out, tone(990, 0.12, CELESTA, tau=0.05), 0.025, 0.45)
    return out


def cue_crayon_stroke(rng):
    out = silence(0.16)
    paper = bandpass(noise(rng, 0.14), 500, 1800)
    env = swell(len(paper), 0.015, 0.04)
    add(out, shape(paper, env), 0.0, 0.75)
    add(out, tone(784, 0.12, CELESTA, tau=0.04), 0.01, 0.35)
    return out


def cue_bucket_fill(rng):
    out = silence(0.34)
    pour = bandpass(noise(rng, 0.28), 450, 1600)
    env = [math.sin(math.pi * min(1.0, i / len(pour) * 1.1)) ** 1.2 for i in range(len(pour))]
    add(out, shape(pour, env), 0.0, 0.85)
    add(out, tone(523, 0.18, CELESTA, tau=0.05), 0.02, 0.4)
    add(out, tone(784, 0.16, WOOD, tau=0.05), 0.16, 0.35)
    return out


def cue_coloring_page_flip(rng):
    out = silence(0.32)
    swish = bandpass(noise(rng, 0.26), 400, 1600)
    env = [math.sin(math.pi * i / len(swish)) ** 1.6 for i in range(len(swish))]
    add(out, shape(swish, env), 0.0, 0.9)
    add(out, tone(440, 0.16, WOOD, tau=0.045), 0.12, 0.5)
    return out


def cue_wind_down_chime(rng):
    out = silence(1.01)
    add(out, tone(784, 1.0, CELESTA, tau=0.28), 0.0, 0.9)
    add(out, tone(659, 0.7, CELESTA, tau=0.22), 0.32, 0.8)
    return out


def cue_wind_down_yawn(rng):
    def f0(u):
        return 210 - 70 * u

    def formants(u):
        return 700 - 250 * u, 1200 - 300 * u

    voice = formant_voice(0.65, f0, formants, 0.35, rng, q=5.0)
    env = [math.sin(math.pi * min(1.0, i / (0.65 * RATE) * 1.15)) ** 1.4 for i in range(len(voice))]
    return shape(voice, env)


# (frames, target RMS) per cue.
CUES: dict[str, tuple[Callable, int, float]] = {
    "airplane_barrel_roll": (cue_airplane_barrel_roll, 12348, 0.183),
    "airplane_sky_entry": (cue_airplane_sky_entry, 14332, 0.167),
    "block_knock": (cue_block_knock, 7056, 0.124),
    "bug_flutter_chime": (cue_bug_flutter_chime, 9702, 0.215),
    "bug_garden_entry": (cue_bug_garden_entry, 12348, 0.220),
    "bug_leaf_shake": (cue_bug_leaf_shake, 6174, 0.165),
    "bucket_fill": (cue_bucket_fill, 7056, 0.18),
    "bug_power_up_explosion": (cue_bug_power_up_explosion, 12105, 0.22),
    "bug_shell_bonk": (cue_bug_shell_bonk, 5292, 0.215),
    "bug_splat_pop": (cue_bug_splat_pop, 4851, 0.225),
    "celebration_fanfare": (cue_celebration_fanfare, 18742, 0.172),
    "cloud_puff": (cue_cloud_puff, 7497, 0.103),
    "color_sort_entry": (cue_color_sort_entry, 12789, 0.224),
    "coloring_entry": (cue_coloring_entry, 12789, 0.210),
    "coloring_page_flip": (cue_coloring_page_flip, 7056, 0.140),
    "crane_stack": (cue_crane_stack, 6173, 0.286),
    "crayon_pick": (cue_crayon_pick, 3969, 0.175),
    "crayon_stroke": (cue_crayon_stroke, 3528, 0.130),
    "dig_site_entry": (cue_dig_site_entry, 12347, 0.280),
    "dump_truck_load": (cue_dump_truck_load, 6174, 0.249),
    "dump_truck_rumble": (cue_dump_truck_rumble, 11025, 0.111),
    "excavator_scoop": (cue_excavator_scoop, 9261, 0.117),
    "fire_big_hit": (cue_fire_big_hit, 8820, 0.200),
    "fire_out": (cue_fire_out, 13230, 0.200),
    "fire_station_entry": (cue_fire_station_entry, 12789, 0.281),
    "move_and_go_entry": (cue_move_and_go_entry, 13230, 0.197),
    "move_gentle_wiggle": (cue_move_gentle_wiggle, 5733, 0.153),
    "move_step_reward": (cue_move_step_reward, 10584, 0.216),
    "ocean_bubble_pop": (cue_ocean_bubble_pop, 3528, 0.210),
    "ocean_crab_snap": (cue_ocean_crab_snap, 5733, 0.195),
    "ocean_puffer_boing": (cue_ocean_puffer_boing, 8379, 0.225),
    "ocean_reef_entry": (cue_ocean_reef_entry, 13230, 0.225),
    "ocean_reveal_splash": (cue_ocean_reveal_splash, 9261, 0.220),
    "ocean_slime_squish": (cue_ocean_slime_squish, 6174, 0.215),
    "ocean_spot_rustle": (cue_ocean_spot_rustle, 5733, 0.155),
    "ocean_whale_song": (cue_ocean_whale_song, 20947, 0.235),
    "rainbow_ring_chime": (cue_rainbow_ring_chime, 14112, 0.214),
    "shape_bounce_back": (cue_shape_bounce_back, 6174, 0.167),
    "shape_hint_pop": (cue_shape_hint_pop, 3969, 0.177),
    "shape_snap_chime": (cue_shape_snap_chime, 9261, 0.226),
    "shape_sorter_entry": (cue_shape_sorter_entry, 12789, 0.224),
    "sky_star_chime": (cue_sky_star_chime, 12127, 0.210),
    "slime_bubble_pop": (cue_slime_bubble_pop, 3528, 0.210),
    "slime_color_splash": (cue_slime_color_splash, 7056, 0.210),
    "slime_lab_entry": (cue_slime_lab_entry, 12348, 0.220),
    "slime_squish": (cue_slime_squish, 6174, 0.215),
    "slime_treasure_pop": (cue_slime_treasure_pop, 10143, 0.225),
    "traffic_cone_beep": (cue_traffic_cone_beep, 7054, 0.268),
    "train_animal_hop": (cue_train_animal_hop, 7938, 0.215),
    "train_bell": (cue_train_bell, 11466, 0.225),
    "train_chug": (cue_train_chug, 5292, 0.165),
    "train_whistle": (cue_train_whistle, 13671, 0.240),
    "train_yard_entry": (cue_train_yard_entry, 14994, 0.235),
    "water_spray": (cue_water_spray, 12127, 0.107),
    "wind_down_chime": (cue_wind_down_chime, 22269, 0.274),
    "wind_down_yawn": (cue_wind_down_yawn, 14332, 0.220),
}


# One-pole lowpass cutoff (Hz) per cue; noise-based Foley is darkened the most.
WARMTH = {
    "airplane_barrel_roll": 1800,
    "bug_leaf_shake": 2600,
    "bug_power_up_explosion": 2400,
    "bug_splat_pop": 2400,
    "cloud_puff": 1800,
    "bucket_fill": 1900,
    "coloring_page_flip": 1800,
    "crayon_stroke": 1900,
    "dump_truck_load": 1500,
    "excavator_scoop": 2000,
    "ocean_slime_squish": 2200,
    "ocean_spot_rustle": 1700,
    "ocean_whale_song": 2400,
    "slime_color_splash": 2300,
    "slime_squish": 2100,
    "train_chug": 1600,
    "train_whistle": 2800,
    "water_spray": 2000,
    "wind_down_chime": 3000,
    "wind_down_yawn": 1500,
}


def finish(
    x: Signal, frames: int, target_rms: float, warmth: float
) -> tuple[Signal, float, float]:
    x = lowpass((x + [0.0] * frames)[:frames], warmth)
    mean = sum(x) / frames
    x = [v - mean for v in x]
    fade_in = int(FADE_IN_S * RATE)
    fade_out = min(int(FADE_OUT_S * RATE), frames // 4)
    for i in range(min(fade_in, frames)):
        x[i] *= i / fade_in
    for i in range(fade_out):
        x[frames - 1 - i] *= 0.5 - 0.5 * math.cos(math.pi * i / fade_out)
    return normalize(x, target_rms)


def rms_of(x: Signal) -> float:
    return math.sqrt(sum(v * v for v in x) / len(x))


def soft_limit(x: Signal, gain: float) -> Signal:
    return [PEAK * math.tanh(gain * v / PEAK) for v in x]


def normalize(x: Signal, target_rms: float) -> tuple[Signal, float, float]:
    """Match `target_rms` under a soft ceiling at PEAK.

    Sparse percussive cues have high crest factors, so hitting the target RMS
    with linear gain would clip; the tanh ceiling lets them reach it without a
    hard clip, up to MAX_DRIVE times the gain that would just touch PEAK.
    """
    peak = max(abs(v) for v in x)
    low = target_rms / rms_of(x)
    high = max(low, MAX_DRIVE * PEAK / peak)
    for _ in range(24):
        mid = (low + high) / 2
        if rms_of(soft_limit(x, mid)) < target_rms:
            low = mid
        else:
            high = mid
    y = soft_limit(x, high)
    return y, rms_of(y), max(abs(v) for v in y)


def write_wav(path: Path, x: Signal) -> None:
    samples = array.array("h", (int(round(max(-1.0, min(1.0, v)) * 32767)) for v in x))
    with wave.open(str(path), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(samples.tobytes())


def render(name: str) -> tuple[Signal, float, float]:
    builder, frames, target_rms = CUES[name]
    rng = random.Random(f"playbox-sfx-{name}")
    return finish(builder(rng), frames, target_rms, WARMTH.get(name, 4500))


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    parser.add_argument("cues", nargs="*", metavar="CUE")
    parser.add_argument(
        "--out", default=Path(__file__).resolve().parent.parent / "assets" / "audio", type=Path
    )
    parser.add_argument("--list", action="store_true")
    args = parser.parse_args()

    if args.list:
        print("\n".join(sorted(CUES)))
        return 0
    unknown = [c for c in args.cues if c not in CUES]
    if unknown:
        print(f"unknown cue(s): {', '.join(unknown)} (see --list)", file=sys.stderr)
        return 2

    args.out.mkdir(parents=True, exist_ok=True)
    print(f"{'cue':22} {'sec':>5} {'rms':>6} {'target':>6} {'peak':>5}")
    too_quiet = []
    for name in args.cues or sorted(CUES):
        x, rms, peak = render(name)
        write_wav(args.out / f"{name}.wav", x)
        print(f"{name:22} {len(x) / RATE:5.2f} {rms:6.3f} {CUES[name][2]:6.3f} {peak:5.2f}")
        if rms < 0.85 * CUES[name][2]:
            too_quiet.append(name)
    if too_quiet:
        print(f"under 85% of target RMS: {', '.join(too_quiet)}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
