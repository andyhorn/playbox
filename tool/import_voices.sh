#!/usr/bin/env bash
# Import family voice recordings as Playbox spoken clips.
#
# Usage: tool/import_voices.sh FOLDER
#
# Each file in FOLDER named after a phrase in tool/voice_phrases.md
# (e.g. shape_circle.m4a) is converted to 16-bit mono 22050 Hz WAV, trimmed of
# leading and trailing silence, loudness-matched, and written over the bundled
# clip in assets/audio/. Files that match no phrase are reported and skipped.
set -euo pipefail

cd "$(dirname "$0")/.."

if [[ $# -ne 1 || ! -d "$1" ]]; then
  echo "Usage: tool/import_voices.sh FOLDER" >&2
  exit 2
fi
src_dir="$1"
out_dir="assets/audio"
tmp_dir="$(mktemp -d)"
trap 'rm -rf "$tmp_dir"' EXIT

known=$(grep -o '`\(greeting\|shape\|praise\|move\|color\)_[a-z_]*`' tool/voice_phrases.md | tr -d '`')

imported=0
for file in "$src_dir"/*; do
  [[ -f "$file" ]] || continue
  name="$(basename "$file")"
  stem="${name%.*}"
  if ! grep -qx "$stem" <<<"$known"; then
    echo "skip   $name (not in tool/voice_phrases.md)"
    continue
  fi
  case "$stem" in
    move_*) target="$out_dir/$stem.wav" ;;
    *) target="$out_dir/voice_$stem.wav" ;;
  esac
  raw="$tmp_dir/$stem.wav"
  if ! afconvert -f WAVE -d LEI16@22050 -c 1 "$file" "$raw" 2>/dev/null; then
    echo "FAIL   $name (could not decode)" >&2
    continue
  fi
  python3 - "$raw" "$target" <<'PY'
import array, math, sys, wave

TARGET_RMS, PEAK, SILENCE, PAD_S = 0.08, 0.89, 0.01, 0.05
with wave.open(sys.argv[1]) as w:
    rate = w.getframerate()
    x = [s / 32768 for s in array.array("h", w.readframes(w.getnframes()))]
loud = [i for i, v in enumerate(x) if abs(v) > SILENCE]
if not loud:
    sys.exit("silent recording")
pad = int(PAD_S * rate)
x = x[max(0, loud[0] - pad): loud[-1] + pad]
gain = TARGET_RMS / math.sqrt(sum(v * v for v in x) / len(x))
gain = min(gain, PEAK / max(abs(v) for v in x))
fade = int(0.01 * rate)
x = [v * gain for v in x]
for i in range(min(fade, len(x))):
    x[i] *= i / fade
    x[-1 - i] *= i / fade
with wave.open(sys.argv[2], "wb") as o:
    o.setnchannels(1); o.setsampwidth(2); o.setframerate(rate)
    o.writeframes(array.array("h", [int(v * 32767) for v in x]).tobytes())
PY
  echo "import $name -> $target"
  imported=$((imported + 1))
done
echo "Imported $imported clip(s). Rebuild the app to hear them."
