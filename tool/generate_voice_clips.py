#!/usr/bin/env python3
"""Generate, audition, normalize, and encode Playbox v2 spoken voice clips.

Outputs:
  - Lossless PCM 44.1 kHz 16-bit mono WAV masters under `assets_src/audio/voice/`
    (checked in outside the Flutter bundle, plus 26 audited isolated phonics WAVs
    under `assets_src/audio/voice/phonics_isolated/`).
  - Bundled 80 kbps mono AAC-LC `.m4a` clips under `assets/audio/voice/` matching
    every `VoiceCue.bundledAssetPath` in `lib/ports/voice_port.dart` (111 clips).

Requirements (macOS):
  - `/usr/bin/say` (requires access to macOS Speech Synthesis daemon; run outside
    a restricted sandbox if `say` produces 0-byte audio).
  - `/usr/bin/afconvert` (mono AAC-LC `.m4a` encoder).
"""

from __future__ import annotations

import argparse
import array
import math
import subprocess
import sys
import tempfile
import wave
from dataclasses import dataclass
from pathlib import Path

SAMPLE_RATE = 44100
TARGET_RMS_DBFS = -18.0
PEAK_LIMIT_DBFS = -1.5
SILENCE_THRESHOLD_DBFS = -42.0
DEFAULT_VOICE = "Samantha"
DEFAULT_RATE_WPM = 165
AAC_BITRATE = 80000


@dataclass(frozen=True)
class LetterSpec:
    letter: str
    ipa: str
    anchor_word: str
    # Apple Speech Synthesis [[inpt PHON]] phoneme string for isolated US phonics.
    apple_phoneme: str
    # Spoken respelling fallback if phoneme mode produces empty audio.
    fallback_text: str
    # True for plosive stop consonants that need aggressive trailing-schwa trim.
    is_stop_consonant: bool = False


LETTER_SPECS: tuple[LetterSpec, ...] = (
    LetterSpec("A", "/æ/", "Apple", "AE1", "aah", False),
    LetterSpec("B", "/b/", "Bus", "bUX", "buh", True),
    LetterSpec("C", "/k/", "Cat", "kUX", "kuh", True),
    LetterSpec("D", "/d/", "Duck", "dUX", "duh", True),
    LetterSpec("E", "/ɛ/", "Egg", "EH1", "eh", False),
    LetterSpec("F", "/f/", "Fire truck", "ff", "fff", False),
    LetterSpec("G", "/g/", "Goat", "gUX", "guh", True),
    LetterSpec("H", "/h/", "Hat", "hUX", "huh", False),
    LetterSpec("I", "/ɪ/", "Igloo", "IH1", "ih", False),
    LetterSpec("J", "/dʒ/", "Jet", "JUX", "juh", True),
    LetterSpec("K", "/k/", "Kite", "kUX", "kuh", True),
    LetterSpec("L", "/l/", "Lion", "ll", "lll", False),
    LetterSpec("M", "/m/", "Moon", "mm", "mmm", False),
    LetterSpec("N", "/n/", "Nest", "nn", "nnn", False),
    LetterSpec("O", "/ɑ/", "Octopus", "AA1", "ahh", False),
    LetterSpec("P", "/p/", "Pig", "pUX", "puh", True),
    LetterSpec("Q", "/kw/", "Queen", "kwUX", "kwuh", True),
    LetterSpec("R", "/ɹ/", "Rocket", "rr", "rrr", False),
    LetterSpec("S", "/s/", "Sun", "ss", "sss", False),
    LetterSpec("T", "/t/", "Turtle", "tUX", "tuh", True),
    LetterSpec("U", "/ʌ/", "Umbrella", "UX1", "uh", False),
    LetterSpec("V", "/v/", "Van", "vv", "vvv", False),
    LetterSpec("W", "/w/", "Wagon", "wUX", "wuh", False),
    LetterSpec("X", "/ks/", "Fox", "ks", "kss", False),
    LetterSpec("Y", "/j/", "Yo-yo", "yUX", "yuh", False),
    LetterSpec("Z", "/z/", "Zebra", "zz", "zzz", False),
)

COUNTING_AFFIRMATIONS: tuple[tuple[str, str], ...] = (
    ("yay_counted_all", "Yay! You counted them all!"),
    ("awesome_counting", "Awesome counting!"),
    ("great_job", "Great job!"),
)


def read_wav_mono_i16(path: Path) -> list[int]:
    with wave.open(str(path), "rb") as wf:
        channels = wf.getnchannels()
        sampwidth = wf.getsampwidth()
        framerate = wf.getframerate()
        nframes = wf.getnframes()
        raw = wf.readframes(nframes)
    if sampwidth != 2:
        raise ValueError(f"Expected 16-bit PCM in {path}, got {sampwidth * 8}-bit")
    if framerate != SAMPLE_RATE:
        raise ValueError(f"Expected {SAMPLE_RATE} Hz in {path}, got {framerate} Hz")
    samples = array.array("h")
    samples.frombytes(raw)
    if sys.byteorder == "big":
        samples.byteswap()
    if channels == 1:
        return list(samples)
    # Mix down to mono if needed.
    mono: list[int] = []
    for i in range(0, len(samples), channels):
        mono.append(sum(samples[i : i + channels]) // channels)
    return mono


def write_wav_mono_i16(path: Path, samples: list[int]) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    clamped = array.array("h", (max(-32768, min(32767, int(s))) for s in samples))
    if sys.byteorder == "big":
        clamped.byteswap()
    with wave.open(str(path), "wb") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(SAMPLE_RATE)
        wf.writeframes(clamped.tobytes())


def compute_rms_dbfs(samples: list[int]) -> float:
    if not samples:
        return -120.0
    mean_sq = sum((s / 32768.0) ** 2 for s in samples) / len(samples)
    if mean_sq <= 1e-12:
        return -120.0
    return 10.0 * math.log10(mean_sq)


def compute_peak_linear(samples: list[int]) -> float:
    if not samples:
        return 0.0
    return max(abs(s) for s in samples) / 32768.0


def trim_silence(
    samples: list[int],
    threshold_dbfs: float = SILENCE_THRESHOLD_DBFS,
    pad_ms: int = 18,
    fade_ms: int = 6,
) -> list[int]:
    if not samples:
        return []
    threshold = int(32768.0 * (10.0 ** (threshold_dbfs / 20.0)))
    window = max(1, int(SAMPLE_RATE * 0.005))  # 5ms window

    start = 0
    for i in range(0, len(samples), window):
        if max(abs(s) for s in samples[i : i + window]) >= threshold:
            start = i
            break
    else:
        return []

    end = len(samples)
    for i in range(len(samples) - window, start, -window):
        if max(abs(s) for s in samples[i : i + window]) >= threshold:
            end = min(len(samples), i + window)
            break

    pad = int(SAMPLE_RATE * (pad_ms / 1000.0))
    start = max(0, start - pad)
    end = min(len(samples), end + pad)
    trimmed = list(samples[start:end])

    fade = min(int(SAMPLE_RATE * (fade_ms / 1000.0)), len(trimmed) // 4)
    for i in range(fade):
        gain = i / max(1, fade)
        trimmed[i] = int(trimmed[i] * gain)
        trimmed[-(i + 1)] = int(trimmed[-(i + 1)] * gain)
    return trimmed


def trim_stop_consonant_schwa(samples: list[int]) -> list[int]:
    """Tighten trailing voiced schwa tail on stop consonants (/b/, /d/, /g/, /k/, /p/, /t/)."""
    trimmed = trim_silence(samples, threshold_dbfs=-38.0, pad_ms=10, fade_ms=8)
    max_samples = int(SAMPLE_RATE * 0.24)  # Cap isolated stop burst + minimal release at 240ms.
    if len(trimmed) > max_samples:
        trimmed = trimmed[:max_samples]
        fade = int(SAMPLE_RATE * 0.025)
        for i in range(fade):
            gain = 1.0 - (i / max(1, fade))
            trimmed[-(fade - i)] = int(trimmed[-(fade - i)] * gain)
    return trimmed


def normalize_loudness(
    samples: list[int],
    target_rms_dbfs: float = TARGET_RMS_DBFS,
    peak_limit_dbfs: float = PEAK_LIMIT_DBFS,
) -> list[int]:
    if not samples:
        return []
    current_rms = compute_rms_dbfs(samples)
    if current_rms <= -90.0:
        return samples
    gain = 10.0 ** ((target_rms_dbfs - current_rms) / 20.0)
    peak = compute_peak_linear(samples)
    max_linear = 10.0 ** (peak_limit_dbfs / 20.0)
    if peak * gain > max_linear and peak > 0:
        gain = max_linear / peak
    return [max(-32767, min(32767, int(round(s * gain)))) for s in samples]


def silence_samples(duration_ms: int) -> list[int]:
    return [0] * int(SAMPLE_RATE * (duration_ms / 1000.0))


def synthesize_with_say(
    text: str,
    voice: str,
    rate_wpm: int,
    tmp_dir: Path,
) -> list[int]:
    out_wav = tmp_dir / "say_out.wav"
    if out_wav.exists():
        out_wav.unlink()
    cmd = [
        "/usr/bin/say",
        "-v",
        voice,
        "-r",
        str(rate_wpm),
        "--data-format=LEI16@44100",
        "--file-format=WAVE",
        "-o",
        str(out_wav),
        text,
    ]
    subprocess.run(cmd, check=True)
    if not out_wav.exists():
        raise RuntimeError(f"/usr/bin/say did not create {out_wav}")
    samples = read_wav_mono_i16(out_wav)
    if not samples:
        raise RuntimeError(
            "/usr/bin/say produced 0 audio samples. On macOS this happens when "
            "run inside a sandbox that blocks com.apple.speech.speechsynthesisd; "
            "re-run outside the sandbox."
        )
    return samples


def encode_m4a(wav_path: Path, m4a_path: Path) -> None:
    m4a_path.parent.mkdir(parents=True, exist_ok=True)
    cmd = [
        "/usr/bin/afconvert",
        "-f",
        "m4af",
        "-d",
        "aac",
        "-b",
        str(AAC_BITRATE),
        "-c",
        "1",
        str(wav_path),
        str(m4a_path),
    ]
    subprocess.run(cmd, check=True)


def audition_phonics_clip(letter: str, wav_path: Path) -> tuple[bool, str]:
    samples = read_wav_mono_i16(wav_path)
    duration_s = len(samples) / SAMPLE_RATE
    rms_db = compute_rms_dbfs(samples)
    peak = compute_peak_linear(samples)
    ok = (
        0.06 <= duration_s <= 0.65
        and rms_db >= -32.0
        and peak <= 0.99
    )
    status = "PASS" if ok else "FAIL"
    return ok, (
        f"[{status}] phonics_{letter.lower()}.wav: "
        f"dur={duration_s:.3f}s rms={rms_db:.1f}dBFS peak={peak:.3f}"
    )


def generate_all(repo_root: Path, voice: str, rate_wpm: int) -> None:
    src_root = repo_root / "assets_src" / "audio" / "voice"
    dst_root = repo_root / "assets" / "audio" / "voice"
    phonics_dir = src_root / "phonics_isolated"

    with tempfile.TemporaryDirectory() as tmp_str:
        tmp_dir = Path(tmp_str)

        # Preflight check so we fail fast if macOS say is sandbox-blocked.
        preflight = synthesize_with_say("Find", voice, rate_wpm, tmp_dir)
        find_prefix = normalize_loudness(trim_silence(preflight))

        # 1. Generate & audition all 26 isolated US phonics clips.
        # Note: Modern macOS Samantha voice ignores legacy [[inpt PHON]] tags
        # and reads them aloud verbatim, so synthesize from tuned phonics
        # respellings directly and tighten stop consonants to prevent schwa.
        phonics_samples: dict[str, list[int]] = {}
        audition_failures: list[str] = []
        print("=== Auditing 26 isolated US phonics clips ===")
        for spec in LETTER_SPECS:
            raw = synthesize_with_say(spec.fallback_text, voice, rate_wpm - 10, tmp_dir)
            cleaned = (
                trim_stop_consonant_schwa(raw)
                if spec.is_stop_consonant
                else trim_silence(raw, threshold_dbfs=-38.0, pad_ms=14, fade_ms=6)
            )
            max_nonstop = int(SAMPLE_RATE * 0.58)
            if not spec.is_stop_consonant and len(cleaned) > max_nonstop:
                cleaned = cleaned[:max_nonstop]
                fade = int(SAMPLE_RATE * 0.030)
                for i in range(fade):
                    gain = 1.0 - (i / max(1, fade))
                    cleaned[-(fade - i)] = int(cleaned[-(fade - i)] * gain)
            normalized = normalize_loudness(cleaned)
            phonics_wav = phonics_dir / f"phonics_{spec.letter.lower()}.wav"
            write_wav_mono_i16(phonics_wav, normalized)
            ok, msg = audition_phonics_clip(spec.letter, phonics_wav)
            print(msg)
            if not ok:
                audition_failures.append(msg)
            phonics_samples[spec.letter] = normalized

        if audition_failures:
            raise RuntimeError(
                f"{len(audition_failures)} isolated phonics clips failed audition gate:\n"
                + "\n".join(audition_failures)
            )

        def save_and_encode(rel_path: str, samples: list[int]) -> None:
            final_samples = normalize_loudness(trim_silence(samples))
            wav_path = src_root / f"{rel_path}.wav"
            m4a_path = dst_root / f"{rel_path}.m4a"
            write_wav_mono_i16(wav_path, final_samples)
            encode_m4a(wav_path, m4a_path)

        # 2. 78 Letter Find clips (26 name prompts, 26 phonics prompts, 26 reinforcements).
        print("=== Generating 78 Letter Find voice clips ===")
        for spec in LETTER_SPECS:
            low = spec.letter.lower()
            # Letter name prompt: "Find A!"
            name_raw = synthesize_with_say(f"Find {spec.letter}!", voice, rate_wpm, tmp_dir)
            save_and_encode(f"letters/find_name_{low}", name_raw)

            # Letter phonics prompt: "Find /æ/!" (spliced from audited isolated phonics)
            phonics_prompt = find_prefix + silence_samples(70) + phonics_samples[spec.letter]
            save_and_encode(f"letters/find_phonics_{low}", phonics_prompt)

            # Letter reinforcement: "A! A says /æ/ — Apple!"
            lead_raw = synthesize_with_say(
                f"{spec.letter}! {spec.letter} says", voice, rate_wpm, tmp_dir
            )
            word_raw = synthesize_with_say(f"{spec.anchor_word}!", voice, rate_wpm, tmp_dir)
            reinforce = (
                normalize_loudness(trim_silence(lead_raw))
                + silence_samples(75)
                + phonics_samples[spec.letter]
                + silence_samples(130)
                + normalize_loudness(trim_silence(word_raw))
            )
            save_and_encode(f"letters/reinforce_{low}", reinforce)

        # 3. 10 Number Find prompts ("Find 1!" .. "Find 10!").
        print("=== Generating 10 Number Find voice clips ===")
        for n in range(1, 11):
            raw = synthesize_with_say(f"Find {n}!", voice, rate_wpm, tmp_dir)
            save_and_encode(f"numbers/find_{n}", raw)

        # 4. 23 Count Play clips (10 prompts, 10 atomic counts, 3 affirmations).
        print("=== Generating 23 Count Play voice clips ===")
        for n in range(1, 11):
            prompt_raw = synthesize_with_say(
                f"Let's count to {n}!", voice, rate_wpm, tmp_dir
            )
            save_and_encode(f"counting/prompt_{n}", prompt_raw)

            count_raw = synthesize_with_say(f"{n}!", voice, rate_wpm, tmp_dir)
            save_and_encode(f"counting/count_{n}", count_raw)

        for slug, text in COUNTING_AFFIRMATIONS:
            raw = synthesize_with_say(text, voice, rate_wpm, tmp_dir)
            save_and_encode(f"counting/affirm_{slug}", raw)

    m4a_files = sorted(dst_root.rglob("*.m4a"))
    total_bytes = sum(p.stat().st_size for p in m4a_files)
    print(
        f"Done! Generated {len(m4a_files)} bundled .m4a clips "
        f"({total_bytes / 1024:.1f} KB total) + WAV masters under {src_root}."
    )


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--voice", default=DEFAULT_VOICE)
    parser.add_argument("--rate", type=int, default=DEFAULT_RATE_WPM)
    args = parser.parse_args()

    repo_root = Path(__file__).resolve().parent.parent
    generate_all(repo_root, voice=args.voice, rate_wpm=args.rate)


if __name__ == "__main__":
    main()
