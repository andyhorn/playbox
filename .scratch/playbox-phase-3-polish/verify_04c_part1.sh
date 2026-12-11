#!/usr/bin/env bash
# 04c part 1 success criteria SC1-SC7. Exit 0 = all green.
set -euo pipefail
cd "$(dirname "$0")/../.."

fail() { echo "FAIL: $1" >&2; exit 1; }
base=$(git merge-base main HEAD) || fail "no local main branch (see the Orca worktree risk in the plan)"
port=lib/ports/bundled_rive_actor_port.dart

echo "SC1 analyze + test"; bash tool/verify.sh

echo "SC2 named tests exist"
while IFS= read -r name; do
  grep -rqF "'$name'" test || fail "missing test: $name"
done <<'NAMES'
the Airplane shows its sprite and follows the controller without a Rive file
the propeller spins by day and rests open in Wind-Down
a Rive Airplane receives sleep, pitch and celebration
a Rive Airplane rolls and bounces once per tap without Flame effects
leaving Airplane Sky disposes the Rive Airplane
Airplane art matches its box proportions
stageFractions normalises stage pixels
NAMES

echo "SC3 controllers untouched"
git diff --quiet "$base" -- lib/controllers/ || fail "lib/controllers changed"
[[ -z "$(git ls-files --others --exclude-standard lib/controllers)" ]] || fail "new file in lib/controllers"

echo "SC4 rive stays in the port, no new .riv"
[[ "$(grep -rlE "^import 'package:(rive|flame_rive)/" lib)" == "$port" ]] || fail "rive imported outside the port"
[[ "$(ls assets/rive)" == fire_truck.riv ]] || fail "unexpected file in assets/rive"

echo "SC5 shared sway constants and star conversion"
if grep -nE '_treeSway|_cloudDriftPixels' lib/flame/fire_station_game.dart lib/flame/construction_game.dart; then
  fail "a World still has its own sway constants"
fi
for f in lib/flame/fire_station_game.dart lib/flame/construction_game.dart; do
  grep -q 'stageFractions(' "$f" || fail "$f doesn't use stageFractions"
done

echo "SC6 Home Hub toy untouched"
git diff --quiet "$base" -- assets/images/home_airplane_sky.png || fail "home_airplane_sky.png changed"

echo "SC7 new Dart files formatted"
files=()
while IFS= read -r line; do files+=("$line"); done < <({ git diff --name-only --diff-filter=A "$base" -- '*.dart'; git ls-files --others --exclude-standard -- '*.dart'; } | sort -u)
(( ${#files[@]} > 0 )) || fail "no new Dart files found"
fvm dart format --output=none --set-exit-if-changed "${files[@]}"

echo "04c part 1: all green"
