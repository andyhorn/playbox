#!/usr/bin/env python3
"""Split one recording of "START - a! ... b! ... c! END" into per-phrase WAVs.

Reading all phrases in one take keeps tone and loudness matched. The recording
is cut at its longest pauses, START and END are discarded, and each phrase is trimmed,
loudness-matched, faded and written as 16-bit mono 22050 Hz WAV.

Usage: split_voice_set.py RECORDING.wav OUTDIR NAME [NAME ...]
"""

from __future__ import annotations

import array
import math
import subprocess
import sys
import tempfile
import wave
from pathlib import Path

TARGET_RATE = 22050
TARGET_RMS = 0.08
FRAME_S = 0.01
MIN_GAP_S = 0.09


def read_wav(path: Path) -> tuple[list[float], int]:
    with wave.open(str(path)) as w:
        assert w.getsampwidth() == 2 and w.getnchannels() == 1, "expected 16-bit mono"
        raw = array.array("h", w.readframes(w.getnframes()))
        return [s / 32768 for s in raw], w.getframerate()


def segment(audio: list[float], rate: int, min_gap: float) -> list[tuple[int, int]]:
    n = int(rate * FRAME_S)
    frames = len(audio) // n
    rms = [math.sqrt(sum(x * x for x in audio[i * n:(i + 1) * n]) / n) for i in range(frames)]
    threshold = max(max(rms) * 0.06, 1e-4)
    segs, start, silent = [], None, 0
    for i, level in enumerate(rms):
        if level > threshold:
            start = i if start is None else start
            silent = 0
        elif start is not None:
            silent += 1
            if silent * FRAME_S >= min_gap:
                segs.append((start * n, (i - silent + 1) * n))
                start, silent = None, 0
    if start is not None:
        segs.append((start * n, frames * n))
    return [(a, b) for a, b in segs if (b - a) / rate > 0.08]


def rms_of(clip: list[float]) -> float:
    return math.sqrt(sum(x * x for x in clip) / len(clip))


def write_wav(path: Path, clip: list[float], rate: int) -> None:
    with wave.open(str(path), "wb") as o:
        o.setnchannels(1)
        o.setsampwidth(2)
        o.setframerate(rate)
        o.writeframes(array.array("h", [int(max(-1, min(1, x)) * 32767) for x in clip]).tobytes())


def main() -> int:
    if len(sys.argv) < 4:
        print(__doc__)
        return 2
    src, outdir, names = Path(sys.argv[1]), Path(sys.argv[2]), sys.argv[3:]
    audio, rate = read_wav(src)
    pieces = segment(audio, rate, MIN_GAP_S)
    wanted = len(names) + 2
    if len(pieces) < wanted:
        print(f"found only {len(pieces)} pieces, need at least {wanted}")
        return 1
    gaps = [pieces[i + 1][0] - pieces[i][1] for i in range(len(pieces) - 1)]
    cuts = sorted(sorted(range(len(gaps)), key=lambda i: gaps[i], reverse=True)[:wanted - 1])
    edges = [-1] + cuts + [len(pieces) - 1]
    segs = [(pieces[edges[i] + 1][0], pieces[edges[i + 1]][1]) for i in range(wanted)]
    print(" ".join(f"{a / rate:.2f}-{b / rate:.2f}" for a, b in segs))

    pad = int(0.05 * rate)
    clips = [audio[max(0, a - pad):b + pad] for a, b in segs[1:-1]]
    peak_scale = 0.89
    outdir.mkdir(parents=True, exist_ok=True)
    fade = int(0.01 * rate)
    for name, clip in zip(names, clips):
        gain = TARGET_RMS / rms_of(clip)
        peak = max(abs(x) for x in clip) * gain
        gain *= min(1.0, peak_scale / peak)
        clip = [x * gain for x in clip]
        for i in range(fade):
            clip[i] *= i / fade
            clip[-1 - i] *= i / fade
        with tempfile.TemporaryDirectory() as tmp:
            master = Path(tmp) / f"{name}.wav"
            write_wav(master, clip, rate)
            subprocess.run(
                ["afconvert", "-f", "WAVE", "-d", f"LEI16@{TARGET_RATE}", "-c", "1",
                 str(master), str(outdir / f"{name}.wav")],
                check=True,
            )
        print(f"{name}: {len(clip) / rate:.2f}s")
    return 0


if __name__ == "__main__":
    sys.exit(main())
