#!/usr/bin/env bash
# Build an unsigned Englobed tvOS IPA for Codemagic → Signulous sideload.
# Xcode 27.0+ (AetherEngine 7.82.0).
set -euo pipefail

cd "$(dirname "$0")/.."

mkdir -p build

MARKETING_VERSION="$(
  awk -F= '/^MARKETING_VERSION/{gsub(/ /,"",$2); print $2; exit}' Config/version.xcconfig
)"
MARKETING_VERSION="${MARKETING_VERSION:-0.1}"
BUILD_NUMBER="${BUILD_NUMBER:-${PLOZZ_BUILD_NUMBER:-}}"
if [[ -z "$BUILD_NUMBER" ]]; then
  BUILD_NUMBER="$(git rev-list --count HEAD 2>/dev/null || echo 1)"
fi
export PLOZZ_BUILD_NUMBER="$BUILD_NUMBER"
IPA_NAME="Englobed-${MARKETING_VERSION}-${BUILD_NUMBER}.ipa"

# Public marketing version for verify-ipa / release tag checks (never secrets).
printf '%s\n' "$MARKETING_VERSION" > build/version.txt
echo "Wrote build/version.txt ($MARKETING_VERSION)"

# Optional Englobed secrets: log lengths only (never values).
for key in TWITCH_CLIENT_ID TMDB_BEARER_TOKEN; do
  val="$(printenv "$key" 2>/dev/null || true)"
  if [[ -n "${val:-}" ]]; then
    echo "$key length=${#val}"
  else
    echo "warning: $key unset (length=0) — app shows not-configured UI"
  fi
done

echo "==> Generating Xcode project (build $BUILD_NUMBER, marketing $MARKETING_VERSION)"
if [[ -x tools/generate-project.sh ]]; then
  tools/generate-project.sh
else
  xcodegen generate
fi

echo "==> Resolving Swift package dependencies"
set +e
xcodebuild -resolvePackageDependencies \
  -project Englobed.xcodeproj \
  -scheme Englobed
resolve_status=$?
set -e
if [[ "$resolve_status" -ne 0 ]]; then
  echo "warning: xcodebuild -resolvePackageDependencies exited $resolve_status — continuing with committed/workspace Package.resolved if present" >&2
fi

write_engine_versions() {
  local resolved=""
  local candidate
  for candidate in \
    "Englobed.xcodeproj/project.xcworkspace/xcshareddata/swiftpm/Package.resolved" \
    "Package.resolved"
  do
    if [[ -f "$candidate" ]]; then
      resolved="$candidate"
      break
    fi
  done

  if [[ -z "$resolved" ]]; then
    echo "warning: Package.resolved not found — skipping build/engine-versions.txt" >&2
    return 0
  fi

  echo "Reading engine pins from $resolved"
  python3 - "$resolved" <<'PY' > build/engine-versions.txt
import json, sys
path = sys.argv[1]
wanted = ("aetherengine", "ffmpegbuild", "libdovi", "libtruehd")
with open(path, encoding="utf-8") as fh:
    data = json.load(fh)
pins = {p.get("identity", "").lower(): p for p in data.get("pins", [])}
for name in wanted:
    pin = pins.get(name)
    if not pin:
        print(f"{name}=MISSING")
        continue
    state = pin.get("state") or {}
    ver = state.get("version") or state.get("revision") or "?"
    print(f"{name}={ver}")
PY
  echo "Wrote build/engine-versions.txt:"
  cat build/engine-versions.txt
}

write_engine_versions

echo "==> Archiving Englobed (unsigned)"
xcodebuild archive \
  -project Englobed.xcodeproj \
  -scheme Englobed \
  -destination 'generic/platform=tvOS' \
  -archivePath build/Englobed.xcarchive \
  CODE_SIGNING_ALLOWED=NO \
  CODE_SIGNING_REQUIRED=NO \
  CODE_SIGN_IDENTITY="" \
  CURRENT_PROJECT_VERSION="$BUILD_NUMBER" \
  MARKETING_VERSION="$MARKETING_VERSION"

APP_DIR="build/Englobed.xcarchive/Products/Applications"
if [[ ! -d "$APP_DIR" ]]; then
  echo "error: archive Applications directory missing at $APP_DIR" >&2
  exit 1
fi

APP_PATH="$(find "$APP_DIR" -maxdepth 1 -name '*.app' -print -quit)"
if [[ -z "$APP_PATH" || ! -d "$APP_PATH" ]]; then
  echo "error: no .app in archive Applications" >&2
  exit 1
fi

echo "==> Packaging IPA (Payload + PlugIns checks)"
rm -rf build/Payload
mkdir -p build/Payload
cp -R "$APP_PATH" build/Payload/

APP_IN_PAYLOAD="$(find build/Payload -maxdepth 1 -name '*.app' -print -quit)"
PLUGINS="$APP_IN_PAYLOAD/PlugIns"
if [[ ! -d "$PLUGINS" ]]; then
  echo "error: Top Shelf PlugIns/ missing in $APP_IN_PAYLOAD" >&2
  exit 1
fi
EXT_APP="$(find "$PLUGINS" -maxdepth 1 -name '*TopShelf*.appex' -print -quit || true)"
if [[ -z "$EXT_APP" ]]; then
  echo "error: Englobed Top Shelf appex not found under PlugIns/" >&2
  exit 1
fi
if [[ ! -f "$APP_IN_PAYLOAD/Info.plist" ]]; then
  echo "error: Info.plist missing in app payload" >&2
  exit 1
fi
if [[ ! -f "$EXT_APP/Info.plist" ]]; then
  echo "error: Info.plist missing in Top Shelf appex" >&2
  exit 1
fi

# AetherEngine embeds FFmpeg as dynamic Aether* frameworks. Signulous resigns
# each embedded framework; an archive missing them must fail before zip.
FRAMEWORKS_DIR="$APP_IN_PAYLOAD/Frameworks"
if [[ ! -d "$FRAMEWORKS_DIR" ]]; then
  echo "error: Frameworks/ missing in $APP_IN_PAYLOAD (expected Aether libav* frameworks)" >&2
  exit 1
fi
shopt -s nullglob
framework_names=()
for fw in "$FRAMEWORKS_DIR"/*.framework; do
  framework_names+=("$(basename "$fw")")
done
shopt -u nullglob
if [[ ${#framework_names[@]} -eq 0 ]]; then
  echo "error: Frameworks/ is empty — expected AetherLibav* (and related) frameworks" >&2
  exit 1
fi
required_needles=(libavcodec libavformat libavutil libswscale libswresample libavfilter)
missing_needles=()
for needle in "${required_needles[@]}"; do
  found=0
  for name in "${framework_names[@]}"; do
    # Flexible match: AetherLibavcodec.framework, Libavcodec.framework, etc.
    lower="$(printf '%s' "$name" | tr '[:upper:]' '[:lower:]')"
    if [[ "$lower" == *"$needle"* ]]; then
      found=1
      break
    fi
  done
  if [[ "$found" -eq 0 ]]; then
    missing_needles+=("$needle")
  fi
done
if [[ ${#missing_needles[@]} -gt 0 ]]; then
  echo "error: Frameworks/ missing expected Aether FFmpeg frameworks containing: ${missing_needles[*]}" >&2
  echo "error: found frameworks:" >&2
  printf '  %s\n' "${framework_names[@]}" >&2
  exit 1
fi
echo "Aether FFmpeg frameworks present (Signulous must resign each embedded framework):"
printf '  %s\n' "${framework_names[@]}"

# Empty Frameworks/ folders confuse some resign tools — remove if empty.
if [[ -d "$APP_IN_PAYLOAD/Frameworks" ]] && [[ -z "$(ls -A "$APP_IN_PAYLOAD/Frameworks")" ]]; then
  rmdir "$APP_IN_PAYLOAD/Frameworks"
  echo "removed empty Frameworks/"
fi

BUNDLE_ID="${BUNDLE_ID:-com.englobed.tv}"
EXT_ID="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$EXT_APP/Info.plist" 2>/dev/null || true)"
if [[ -n "$EXT_ID" && "$EXT_ID" != "${BUNDLE_ID}.TopShelf" ]]; then
  echo "warning: Top Shelf bundle id is '$EXT_ID' (expected ${BUNDLE_ID}.TopShelf)" >&2
fi

rm -f "build/$IPA_NAME" build/Englobed.ipa
(
  cd build
  zip -r "$IPA_NAME" Payload
  ln -sf "$IPA_NAME" Englobed.ipa
)

echo "==> Wrote build/$IPA_NAME"
ls -la "build/$IPA_NAME" build/Englobed.xcarchive

echo "==> Verifying IPA"
scripts/verify-ipa.sh build/Englobed.ipa
