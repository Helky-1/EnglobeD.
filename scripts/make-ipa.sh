#!/usr/bin/env bash
# Build an unsigned Englobed tvOS IPA for Codemagic → Signulous sideload.
set -euo pipefail

cd "$(dirname "$0")/.."

mkdir -p build

echo "==> Generating Xcode project"
if [[ -x tools/generate-project.sh ]]; then
  tools/generate-project.sh
else
  xcodegen generate
fi

echo "==> Archiving Englobed (unsigned)"
xcodebuild archive \
  -project Englobed.xcodeproj \
  -scheme Englobed \
  -destination 'generic/platform=tvOS' \
  -archivePath build/Englobed.xcarchive \
  CODE_SIGNING_ALLOWED=NO \
  CODE_SIGNING_REQUIRED=NO \
  CODE_SIGN_IDENTITY="" \
  CODE_SIGNING_ALLOWED=NO

APP_DIR="build/Englobed.xcarchive/Products/Applications"
if [[ ! -d "$APP_DIR" ]]; then
  echo "error: archive Applications directory missing at $APP_DIR" >&2
  exit 1
fi

echo "==> Packaging IPA (Payload + PlugIns)"
rm -rf build/Payload
mkdir -p build/Payload
# Copy the .app (includes PlugIns / Top Shelf when embedded by the archive)
cp -R "$APP_DIR"/*.app build/Payload/

rm -f build/Englobed.ipa
(
  cd build
  zip -r Englobed.ipa Payload
)

echo "==> Wrote build/Englobed.ipa"
ls -la build/Englobed.ipa build/Englobed.xcarchive
