#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")/.."

echo "Running fvm flutter analyze..."
fvm flutter analyze

echo "Running fvm flutter test..."
fvm flutter test
