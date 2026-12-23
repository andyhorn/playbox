#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")/.."

BUILD_NUMBER=""
BUILD_NAME=""
DO_UPLOAD=false

while [[ $# -gt 0 ]]; do
  case "$1" in
    --build-number)
      BUILD_NUMBER="$2"
      shift 2
      ;;
    --build-name)
      BUILD_NAME="$2"
      shift 2
      ;;
    --upload)
      DO_UPLOAD=true
      shift
      ;;
    -h|--help)
      cat <<'EOF'
Usage: ./tool/build_testflight.sh [--build-name X.Y.Z] [--build-number N] [--upload]

Builds a signed iPad App Store / TestFlight IPA using FVM Flutter and
ios/ExportOptions.plist.

Options:
  --build-name X.Y.Z   Override CFBundleShortVersionString (defaults to pubspec.yaml)
  --build-number N     Override CFBundleVersion (defaults to pubspec.yaml)
  --upload             Upload the resulting IPA to TestFlight via xcrun altool
                       (requires ASC_KEY_ID, ASC_ISSUER_ID, and AuthKey_<KEY_ID>.p8
                       in ~/.appstoreconnect/private_keys/)
EOF
      exit 0
      ;;
    *)
      echo "Unknown option: $1" >&2
      exit 1
      ;;
  esac
done

BUILD_ARGS=(
  build ipa
  --release
  --export-options-plist=ios/ExportOptions.plist
)

if [[ -n "$BUILD_NAME" ]]; then
  BUILD_ARGS+=("--build-name=$BUILD_NAME")
fi

if [[ -n "$BUILD_NUMBER" ]]; then
  BUILD_ARGS+=("--build-number=$BUILD_NUMBER")
fi

echo "Building Playbox IPA..."
fvm flutter "${BUILD_ARGS[@]}"

IPA_PATH="$(find build/ios/ipa -maxdepth 1 -name '*.ipa' | head -n 1)"
if [[ -z "$IPA_PATH" ]]; then
  echo "Error: No .ipa file found under build/ios/ipa/" >&2
  exit 1
fi

echo "Built IPA: $IPA_PATH"

if [[ "$DO_UPLOAD" == true ]]; then
  if [[ -z "${ASC_KEY_ID:-}" || -z "${ASC_ISSUER_ID:-}" ]]; then
    echo "Error: Set ASC_KEY_ID and ASC_ISSUER_ID to upload via xcrun altool." >&2
    exit 1
  fi

  KEY_FILE="${HOME}/.appstoreconnect/private_keys/AuthKey_${ASC_KEY_ID}.p8"
  if [[ ! -f "$KEY_FILE" ]]; then
    echo "Error: Expected API key file at $KEY_FILE" >&2
    exit 1
  fi

  echo "Uploading $IPA_PATH to TestFlight..."
  xcrun altool --upload-app \
    --type ios \
    --file "$IPA_PATH" \
    --apiKey "$ASC_KEY_ID" \
    --apiIssuer "$ASC_ISSUER_ID"
  echo "Upload complete. Check App Store Connect -> TestFlight in 5-15 minutes."
else
  echo ""
  echo "Next step: upload $IPA_PATH using Apple Transporter, Xcode Organizer, or re-run with:"
  echo "  ASC_KEY_ID=<KEY_ID> ASC_ISSUER_ID=<ISSUER_ID> ./tool/build_testflight.sh --upload"
fi
