#!/usr/bin/env bash
# 04a part 3 success criteria SC1, SC4, SC10, SC11. Exit 0 = all green.
set -euo pipefail
cd "$(dirname "$0")/../.."

fail() { echo "FAIL: $1" >&2; exit 1; }

echo "SC1 analyze + test"; bash tool/verify.sh

echo "SC4 controllers untouched"
git diff --quiet main -- lib/controllers/ || fail "lib/controllers changed"
[[ -z "$(git ls-files --others --exclude-standard lib/controllers)" ]] || fail "new file in lib/controllers"

echo "SC10 layer assets"
for n in tree cloud_1 cloud_2 cloud_3 cloud_4; do
  [[ -f "assets/images/fire_station_$n.png" ]] || fail "missing assets/images/fire_station_$n.png"
done

echo "SC11 registration numbers recorded"
grep -q "^Registration result: PASS" .scratch/playbox-phase-3-polish/art-prompts.md || fail "no passing registration result recorded"

echo "04a part 3: all green"
