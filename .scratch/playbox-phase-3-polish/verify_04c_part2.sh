#!/usr/bin/env bash
# 04c part 2 success criteria SC1-SC6. Exit 0 = all green.
set -euo pipefail
cd "$(dirname "$0")/../.."

fail() { echo "FAIL: $1" >&2; exit 1; }
base=$(git merge-base main HEAD) || fail "no local main branch (see part 1's Orca worktree risk)"

echo "SC1 analyze + test"; bash tool/verify.sh

echo "SC2 named tests exist"
while IFS= read -r name; do
  grep -rqF "'$name'" test || fail "missing test: $name"
done <<'NAMES'
Airplane Sky layers stack sky, sun, hills, night sky, atmosphere, Hotspots, then the Airplane
Airplane Sky eases into Wind-Down and back out
an Airplane Sky opened during Wind-Down is fully night
Airplane Sky stars and moon sit inside the open sky
sky Hotspots fade out where they are when Wind-Down starts
waking mid-fade shows the new Hotspots at full strength
scrolling hills repeat without a gap
near hills scroll faster than far hills
nightTintPaint scales its alpha by opacity
NAMES

echo "SC3 controllers untouched"
git diff --quiet "$base" -- lib/controllers/ || fail "lib/controllers changed"
[[ -z "$(git ls-files --others --exclude-standard lib/controllers)" ]] || fail "new file in lib/controllers"

echo "SC4 sky bundled, no new .riv"
[[ -f assets/images/airplane_sky_backdrop.png ]] || fail "missing airplane_sky_backdrop.png"
[[ -z "$(git diff --name-only --diff-filter=A "$base" -- 'assets/rive/*.riv')" ]] || fail "new .riv file added by this branch"

echo "SC5 nothing else switches on sleep"
# every code line that mentions sleeping must be one of these six. A threshold
# on nightness would slip past, so look for one in review.
while IFS= read -r line; do
  code=${line#*:*:}
  case "$code" in
    *'=> controller.isSleeping ? nightSkyColor : skyColor;'*) ;;
    *'WindDownFade(isSleeping: () => controller.isSleeping)'*) ;;
    *"RiveBoolSync('isSleeping', () => controller.isSleeping)"*) ;;
    *'if (!controller.isSleeping) _shownTargets = controller.targets;'*) ;;
    *'final opacity = controller.isSleeping ? 1 - nightness() : 1.0;'*) ;;
    *'if (controller.isSleeping) _renderSleepFace(canvas);'*) ;;
    *) fail "still switches on sleep: $line" ;;
  esac
done < <(grep -HnE '[sS]leeping' lib/flame/airplane_*.dart | grep -vE ':[[:space:]]*///' || true)

echo "SC6 new Dart files formatted"
files=()
while IFS= read -r line; do files+=("$line"); done < <({ git diff --name-only --diff-filter=A "$base" -- '*.dart'; git ls-files --others --exclude-standard -- '*.dart'; } | sort -u)
(( ${#files[@]} > 0 )) || fail "no new Dart files found"
fvm dart format --output=none --set-exit-if-changed "${files[@]}"

echo "04c part 2: all green"
