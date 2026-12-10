#!/usr/bin/env bash
# 04a part 1 success criteria SC1, SC2, SC4-SC8. Exit 0 = all green.
set -euo pipefail
cd "$(dirname "$0")/../.."

fail() { echo "FAIL: $1" >&2; exit 1; }

echo "SC1 analyze + test"; bash tool/verify.sh

echo "SC2 new test file"
[[ -f test/flame/rive_slot_owner_test.dart ]] || fail "missing test/flame/rive_slot_owner_test.dart"

echo "SC4 controllers untouched"
git diff --quiet main -- lib/controllers/ || fail "lib/controllers changed"
[[ -z "$(git ls-files --others --exclude-standard lib/controllers)" ]] || fail "new file in lib/controllers"

echo "SC5 Fire Truck contract"
c=lib/ports/rive_actor_contracts.dart
for s in "'assets/rive/fire_truck.riv'" "'FireTruck'" "Size(260, 154)" "'FireTruckMachine'" "'FireTruck Data'" \
  "RivePropertySpec('isSleeping', RivePropertyType.boolean)" \
  "RivePropertySpec('isReacting', RivePropertyType.boolean)" \
  "RivePropertySpec('bounce', RivePropertyType.trigger)"; do
  grep -qF "$s" "$c" || fail "$c lacks $s"
done
[[ "$(grep -c 'RivePropertySpec(' "$c")" == 3 ]] || fail "$c must have exactly 3 properties"
if grep -q fireTruck lib/ports/rive_actor_port.dart; then fail "fireTruck still in rive_actor_port.dart"; fi

echo "SC6 rive imports only in the port"
[[ "$(grep -rlE "^import 'package:(rive|flame_rive)/" lib)" == lib/ports/bundled_rive_actor_port.dart ]] || fail "rive imported outside the port"

echo "SC7 art prompt file names"
f=.scratch/playbox-phase-3-polish/art-prompts.md
for n in fire_station_backdrop_plate.png dig_site_backdrop.png dig_site_tree.png dig_site_cloud_1.png \
  excavator.png dump_truck.png crane.png dirt_mound.png block_pad.png \
  airplane_sky_backdrop.png airplane_sky_hills_far.png airplane_sky_hills_near.png airplane.png \
  sky_cloud_1.png sky_cloud_2.png sky_star.png sky_ribbon.png; do
  grep -qF "$n" "$f" || fail "$f lacks $n"
done

echo "SC8 new Dart files formatted"
files=()
while IFS= read -r line; do files+=("$line"); done < <({ git diff --name-only --diff-filter=A main -- '*.dart'; git ls-files --others --exclude-standard -- '*.dart'; } | sort -u)
(( ${#files[@]} > 0 )) || fail "no new Dart files found"
fvm dart format --output=none --set-exit-if-changed "${files[@]}"

echo "04a part 1: all green"
