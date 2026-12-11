#!/usr/bin/env bash
# 04b part 1 success criteria SC1-SC8. Exit 0 = all green.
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
each Dig Site vehicle has a slot and only the active one shows
Rive vehicles receive their state and only an active Crane reacts
a Rive excavator bounces and scoops once per scoop without Flame effects
switching vehicles keeps every Rive slot alive
leaving Dig Site disposes every Rive slot
sprites keep their own proportions inside their box
NAMES

echo "SC3 controllers untouched"
git diff --quiet "$base" -- lib/controllers/ || fail "lib/controllers changed"
[[ -z "$(git ls-files --others --exclude-standard lib/controllers)" ]] || fail "new file in lib/controllers"

echo "SC4 rive stays in the port, no new .riv"
[[ "$(grep -rlE "^import 'package:(rive|flame_rive)/" lib)" == "$port" ]] || fail "rive imported outside the port"
[[ "$(ls assets/rive)" == fire_truck.riv ]] || fail "unexpected file in assets/rive"

echo "SC5 ticket 03 leftovers"
if grep -nE '_hasProperties|\b_stateMachine\b' "$port"; then fail "leftover still in the port"; fi

echo "SC6 one loader, tint out of lib/worlds"
[[ "$(grep -rl 'images.load(' lib/flame)" == lib/flame/sprite_loader.dart ]] || fail "more than one image loader in lib/flame"
if grep -rn 'nightTintPaint' lib/worlds; then fail "tint helper still in lib/worlds"; fi

echo "SC7 storybook controls"
if grep -nE 'Color\(0x|Colors\.' lib/ui/dig_site_stage.dart; then fail "hard-coded colour in the Dig Site controls"; fi

echo "SC8 new Dart files formatted"
files=()
while IFS= read -r line; do files+=("$line"); done < <({ git diff --name-only --diff-filter=A "$base" -- '*.dart'; git ls-files --others --exclude-standard -- '*.dart'; } | sort -u)
(( ${#files[@]} > 0 )) || fail "no new Dart files found"
fvm dart format --output=none --set-exit-if-changed "${files[@]}"

echo "04b part 1: all green"
