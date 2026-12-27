#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")/.."

BUILD_NUMBER=""
BUILD_NAME=""
GROUPS=""
RELEASE_NOTES=""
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
    --groups)
      GROUPS="$2"
      shift 2
      ;;
    --release-notes)
      RELEASE_NOTES="$2"
      shift 2
      ;;
    --upload)
      DO_UPLOAD=true
      shift
      ;;
    -h|--help)
      cat <<'EOF'
Usage: ./tool/build_firebase.sh [--build-name X.Y.Z] [--build-number N] [--groups family] [--release-notes "Notes"] [--upload]

Builds a signed iPad Ad Hoc IPA using FVM Flutter and
ios/ExportOptions-adhoc.plist for Firebase App Distribution.

Options:
  --build-name X.Y.Z     Override CFBundleShortVersionString (defaults to pubspec.yaml)
  --build-number N       Override CFBundleVersion (defaults to pubspec.yaml)
  --groups G1,G2         Comma-separated Firebase tester groups (used with --upload)
  --release-notes TEXT   Release notes shown to testers in Firebase (used with --upload)
  --upload               Upload the resulting IPA via Firebase CLI
                         (requires FIREBASE_APP_ID and `firebase login`)
EOF
      exit 0
      ;;
    *)
      echo "Unknown option: $1" >&2
      exit 1
      ;;
  esac
done

if [[ "$DO_UPLOAD" == true ]]; then
  if [[ -z "${FIREBASE_APP_ID:-}" ]]; then
    echo "Error: Set FIREBASE_APP_ID to upload via Firebase App Distribution." >&2
    exit 1
  fi

  if ! command -v firebase >/dev/null 2>&1; then
    echo "Error: Firebase CLI not found. Install it with: npm install -g firebase-tools" >&2
    exit 1
  fi
fi

BUILD_ARGS=(
  build xcarchive
  --release
)

if [[ -n "$BUILD_NAME" ]]; then
  BUILD_ARGS+=("--build-name=$BUILD_NAME")
fi

if [[ -n "$BUILD_NUMBER" ]]; then
  BUILD_ARGS+=("--build-number=$BUILD_NUMBER")
fi

echo "Archiving Playbox..."
fvm flutter "${BUILD_ARGS[@]}"

# Split archive and export because `flutter build ipa` does not pass
# -allowProvisioningUpdates, which Xcode needs to fetch/create Ad Hoc
# signing assets automatically on a local machine.
echo "Exporting Ad Hoc IPA..."
rm -rf build/ios/ipa
xcodebuild -exportArchive \
  -archivePath build/ios/archive/Runner.xcarchive \
  -exportPath build/ios/ipa \
  -exportOptionsPlist ios/ExportOptions-adhoc.plist \
  -allowProvisioningUpdates

IPA_PATH="$(find build/ios/ipa -maxdepth 1 -name '*.ipa' | head -n 1)"
if [[ -z "$IPA_PATH" ]]; then
  echo "Error: No .ipa file found under build/ios/ipa/" >&2
  exit 1
fi

echo "Built IPA: $IPA_PATH"

if [[ "$DO_UPLOAD" == true ]]; then
  UPLOAD_ARGS=(
    appdistribution:distribute "$IPA_PATH"
    --app "$FIREBASE_APP_ID"
  )

  if [[ -n "$GROUPS" ]]; then
    UPLOAD_ARGS+=(--groups "$GROUPS")
  fi

  if [[ -n "$RELEASE_NOTES" ]]; then
    UPLOAD_ARGS+=(--release-notes "$RELEASE_NOTES")
  fi

  echo "Uploading $IPA_PATH to Firebase App Distribution..."
  firebase "${UPLOAD_ARGS[@]}"
  echo "Upload complete. Check Firebase Console -> App Distribution."
else
  echo ""
  echo "Next step: upload $IPA_PATH to Firebase App Distribution by re-running with:"
  echo "  FIREBASE_APP_ID=<APP_ID> ./tool/build_firebase.sh --groups family --upload"
fi
