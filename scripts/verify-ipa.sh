#!/usr/bin/env bash
# Verify an Englobed unsigned IPA after packaging.
# Usage: scripts/verify-ipa.sh <path-to.ipa>
# Never prints secret values.
set -euo pipefail

cd "$(dirname "$0")/.."

if [[ $# -lt 1 || -z "${1:-}" ]]; then
  echo "usage: scripts/verify-ipa.sh <ipa>" >&2
  exit 1
fi

IPA="$1"
BUNDLE_ID="${BUNDLE_ID:-com.englobed.tv}"

if [[ ! -f "$IPA" ]]; then
  echo "error: IPA not found: $IPA" >&2
  exit 1
fi

size_bytes="$(wc -c < "$IPA" | tr -d ' ')"
if [[ "$size_bytes" -le 0 ]]; then
  echo "error: IPA is empty: $IPA" >&2
  exit 1
fi
echo "IPA size: ${size_bytes} bytes ($(du -h "$IPA" | awk '{print $1}'))"

if [[ ! -f build/version.txt ]]; then
  echo "error: build/version.txt missing (make-ipa.sh should write CFBundleShortVersionString there)" >&2
  exit 1
fi
EXPECTED_VERSION="$(tr -d '[:space:]' < build/version.txt)"
if [[ -z "$EXPECTED_VERSION" ]]; then
  echo "error: build/version.txt is empty" >&2
  exit 1
fi

# Platform floor from Config/version.xcconfig (Englobed uses 26.0, not a legacy 18.0).
EXPECTED_MIN_OS="$(
  awk -F= '/^TVOS_DEPLOYMENT_TARGET/{gsub(/ /,"",$2); print $2; exit}' Config/version.xcconfig
)"
EXPECTED_MIN_OS="${EXPECTED_MIN_OS:-26.0}"

# Top Shelf appex product name from project.yml (target EnglobedTopShelf).
TOPSHELF_NAME="$(
  awk '
    /^  EnglobedTopShelf:/ { in_ts=1; next }
    in_ts && /PRODUCT_NAME:/ {
      gsub(/.*PRODUCT_NAME:[[:space:]]*/, "", $0)
      gsub(/[[:space:]]*$/, "", $0)
      print $0
      exit
    }
    in_ts && /^  [A-Za-z]/ { exit }
  ' project.yml
)"
TOPSHELF_NAME="${TOPSHELF_NAME:-EnglobedTopShelf}"

WORKDIR="$(mktemp -d "${TMPDIR:-/tmp}/verify-ipa.XXXXXX")"
trap 'rm -rf "$WORKDIR"' EXIT

echo "==> Unzipping $IPA for inspection"
unzip -q "$IPA" -d "$WORKDIR"

APP_PATH="$(find "$WORKDIR/Payload" -maxdepth 1 -name '*.app' -print 2>/dev/null | head -1 || true)"
if [[ -z "${APP_PATH:-}" || ! -d "$APP_PATH" ]]; then
  echo "error: Payload/*.app missing inside IPA" >&2
  exit 1
fi

INFO="$APP_PATH/Info.plist"
if [[ ! -f "$INFO" ]]; then
  echo "error: Payload/*.app/Info.plist missing" >&2
  exit 1
fi

plist_print() {
  local key="$1"
  local file="$2"
  if [[ -x /usr/libexec/PlistBuddy ]]; then
    /usr/libexec/PlistBuddy -c "Print :$key" "$file" 2>/dev/null || return 1
    return 0
  fi
  python3 - "$file" "$key" <<'PY'
import plistlib, sys
with open(sys.argv[1], "rb") as fh:
    data = plistlib.load(fh)
key = sys.argv[2]
cur = data
for part in key.split("."):
    if isinstance(cur, dict) and part in cur:
        cur = cur[part]
    else:
        sys.exit(1)
print(cur)
PY
}

got_id="$(plist_print CFBundleIdentifier "$INFO" || true)"
got_ver="$(plist_print CFBundleShortVersionString "$INFO" || true)"
got_min="$(plist_print MinimumOSVersion "$INFO" || true)"
got_platform="$(plist_print DTPlatformName "$INFO" || true)"
# Some builds expose LSRequiresIPhoneOS / UIDeviceFamily instead; also check CFBundleSupportedPlatforms.
if [[ -z "${got_platform:-}" ]]; then
  got_platform="$(plist_print CFBundleSupportedPlatforms:0 "$INFO" 2>/dev/null || true)"
fi

echo "CFBundleIdentifier=$got_id (expected $BUNDLE_ID)"
echo "CFBundleShortVersionString=$got_ver (expected $EXPECTED_VERSION)"
echo "MinimumOSVersion=$got_min (expected $EXPECTED_MIN_OS)"
echo "platform field=$got_platform (expected AppleTVOS)"

if [[ "$got_id" != "$BUNDLE_ID" ]]; then
  echo "error: CFBundleIdentifier mismatch" >&2
  exit 1
fi
if [[ "$got_ver" != "$EXPECTED_VERSION" ]]; then
  echo "error: CFBundleShortVersionString mismatch vs build/version.txt" >&2
  exit 1
fi
if [[ "$got_min" != "$EXPECTED_MIN_OS" ]]; then
  echo "error: MinimumOSVersion mismatch (got '$got_min', expected '$EXPECTED_MIN_OS')" >&2
  exit 1
fi

# Accept AppleTVOS / appletvos.
plat_norm="$(printf '%s' "$got_platform" | tr '[:upper:]' '[:lower:]')"
case "$plat_norm" in
  appletvos) ;;
  *)
    # Fallback: look for AppleTVOS in supported platforms array via python.
    if python3 - "$INFO" <<'PY'
import plistlib, sys
with open(sys.argv[1], "rb") as fh:
    data = plistlib.load(fh)
plats = data.get("CFBundleSupportedPlatforms") or []
ok = any(str(p).lower() == "appletvos" for p in plats)
sys.exit(0 if ok else 1)
PY
    then
      echo "ok: CFBundleSupportedPlatforms contains AppleTVOS"
    else
      echo "error: platform is not AppleTVOS (got '$got_platform')" >&2
      exit 1
    fi
    ;;
esac

PLUGINS="$APP_PATH/PlugIns"
if [[ ! -d "$PLUGINS" ]]; then
  echo "error: Top Shelf PlugIns/ missing in app" >&2
  exit 1
fi
APPEX="$(find "$PLUGINS" -maxdepth 1 -name "${TOPSHELF_NAME}.appex" -print 2>/dev/null | head -1 || true)"
if [[ -z "${APPEX:-}" ]]; then
  # Flexible: any *TopShelf*.appex
  APPEX="$(find "$PLUGINS" -maxdepth 1 -name '*TopShelf*.appex' -print 2>/dev/null | head -1 || true)"
fi
if [[ -z "${APPEX:-}" || ! -d "$APPEX" ]]; then
  echo "error: Top Shelf extension '$TOPSHELF_NAME' not found under PlugIns/" >&2
  echo "error: PlugIns contents:" >&2
  ls -la "$PLUGINS" >&2 || true
  exit 1
fi
echo "ok: Top Shelf appex at $APPEX"

FRAMEWORKS="$APP_PATH/Frameworks"
if [[ ! -d "$FRAMEWORKS" ]]; then
  echo "error: Frameworks/ missing (expected embedded Aether*.framework)" >&2
  exit 1
fi

echo "Frameworks/ contents:"
ls -la "$FRAMEWORKS"

fw_count=0
aether_count=0
for fw in "$FRAMEWORKS"/*.framework; do
  [[ -d "$fw" ]] || continue
  fw_count=$((fw_count + 1))
  base="$(basename "$fw")"
  case "$base" in
    Aether*) aether_count=$((aether_count + 1)) ;;
  esac
done

if [[ "$fw_count" -eq 0 ]]; then
  echo "error: Frameworks/ is empty" >&2
  exit 1
fi
if [[ "$aether_count" -eq 0 ]]; then
  echo "error: Frameworks/ has no Aether*.framework (AetherEngine embed missing)" >&2
  exit 1
fi
echo "ok: Frameworks/ has $fw_count framework(s), $aether_count Aether*"

echo "==> verify-ipa: OK ($IPA)"
exit 0
