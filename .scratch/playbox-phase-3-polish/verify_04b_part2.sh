#!/usr/bin/env bash
# 04b part 2 success criteria SC1-SC7. Exit 0 = all green.
set -euo pipefail
cd "$(dirname "$0")/../.."

fail() { echo "FAIL: $1" >&2; exit 1; }
base=$(git merge-base main HEAD) || fail "no local main branch (see part 1's Orca worktree risk)"

echo "SC1 analyze + test"; bash tool/verify.sh

echo "SC2 named tests exist"
while IFS= read -r name; do
  grep -rqF "'$name'" test || fail "missing test: $name"
done <<'NAMES'
Dig Site layers stack backdrop, sway, dust, night sky, atmosphere, then Toys
Dig Site eases into Wind-Down and back out
a Dig Site opened during Wind-Down is fully night
Dig Site stars and moon sit inside the open sky
AmbientSwayComponent draws at drawWidth
ambient dust draws by day and not at night
Dig Site vehicle art matches its box proportions
NAMES

echo "SC3 controllers untouched"
git diff --quiet "$base" -- lib/controllers/ || fail "lib/controllers changed"
[[ -z "$(git ls-files --others --exclude-standard lib/controllers)" ]] || fail "new file in lib/controllers"

echo "SC4 backdrop bundled, no new .riv"
[[ -f assets/images/dig_site_backdrop.png ]] || fail "missing dig_site_backdrop.png"
[[ "$(ls assets/rive)" == fire_truck.riv ]] || fail "unexpected file in assets/rive"

echo "SC5 nothing snaps on sleep"
for f in lib/flame/construction_game.dart lib/flame/construction_vehicles.dart lib/flame/dig_site_backdrop.dart; do
  # whole-file match, so a line break inside the expression can't hide one; backgroundColor() is the one allowed switch
  snap=$(perl -0777 -ne 's/isSleeping\s*\?\s*nightSkyColor//g; print $& if /[sS]leeping\s*\?|isVisible:\s*\(\)\s*=>\s*controller\.isSleeping/' "$f")
  [[ -z "$snap" ]] || fail "$f still switches on sleep: $snap"
done

echo "SC6 excavator matches the Home Hub toy"
cmp -s assets/images/excavator.png assets/images/home_dig_site.png || fail "excavator differs from home_dig_site"

echo "SC7 new Dart files formatted"
files=()
while IFS= read -r line; do files+=("$line"); done < <({ git diff --name-only --diff-filter=A "$base" -- '*.dart'; git ls-files --others --exclude-standard -- '*.dart'; } | sort -u)
(( ${#files[@]} > 0 )) || fail "no new Dart files found"
fvm dart format --output=none --set-exit-if-changed "${files[@]}"

echo "04b part 2: all green"
