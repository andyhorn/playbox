#!/usr/bin/env bash
# 04a part 2 success criteria SC1, SC2, SC4, SC6, SC8, SC9. Exit 0 = all green.
set -euo pipefail
cd "$(dirname "$0")/../.."

fail() { echo "FAIL: $1" >&2; exit 1; }

echo "SC1 analyze + test"; bash tool/verify.sh

echo "SC2 new test files"
for t in test/flame/wind_down_fade_test.dart test/ui/paper_grain_overlay_test.dart test/worlds/world_assets_test.dart; do
  [[ -f "$t" ]] || fail "missing $t"
done

echo "SC4 controllers untouched"
git diff --quiet main -- lib/controllers/ || fail "lib/controllers changed"
[[ -z "$(git ls-files --others --exclude-standard lib/controllers)" ]] || fail "new file in lib/controllers"

echo "SC6 rive imports only in the port"
[[ "$(grep -rlE "^import 'package:(rive|flame_rive)/" lib)" == lib/ports/bundled_rive_actor_port.dart ]] || fail "rive imported outside the port"

echo "SC8 new Dart files formatted"
files=()
while IFS= read -r line; do files+=("$line"); done < <({ git diff --name-only --diff-filter=A main -- '*.dart'; git ls-files --others --exclude-standard -- '*.dart'; } | sort -u)
(( ${#files[@]} > 0 )) || fail "no new Dart files found"
fvm dart format --output=none --set-exit-if-changed "${files[@]}"

echo "SC9 glossary"
grep -q '^\*\*Nightness\*\*:' GLOSSARY.md || fail "GLOSSARY.md lacks Nightness"

echo "04a part 2: all green"
