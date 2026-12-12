#!/usr/bin/env bash
# Select (or verify) a non-beta Xcode whose major version is >= 27.
# AetherEngine 7.82.0 requires Xcode 27.0+.
#
# On Codemagic (xcode: pinned in codemagic.yaml), if the already-selected
# toolchain is suitable, this script only verifies and prints versions —
# it does not switch Xcode.
set -euo pipefail

MIN_MAJOR=27
REQUIRED_MSG="AetherEngine 7.82.0 requires Xcode 27.0+ — no suitable Xcode on this runner"

echo "==> ci-select-xcode: require major >= $MIN_MAJOR (non-beta)"

# Prefer /usr/libexec/PlistBuddy on macOS; fall back to plutil/python.
read_xcode_short_version() {
  local app="$1"
  local plist="$app/Contents/version.plist"
  if [[ ! -f "$plist" ]]; then
    return 1
  fi
  if [[ -x /usr/libexec/PlistBuddy ]]; then
    /usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$plist" 2>/dev/null || return 1
    return 0
  fi
  if command -v plutil >/dev/null 2>&1; then
    plutil -extract CFBundleShortVersionString raw -o - "$plist" 2>/dev/null || return 1
    return 0
  fi
  python3 - "$plist" <<'PY' 2>/dev/null || return 1
import plistlib, sys
with open(sys.argv[1], "rb") as fh:
    data = plistlib.load(fh)
print(data.get("CFBundleShortVersionString", ""))
PY
}

is_beta_app() {
  local app="$1"
  local base
  base="$(basename "$app")"
  case "$base" in
    *beta*|*Beta*|*BETA*) return 0 ;;
  esac
  # Some installs keep "Beta" in the path elsewhere.
  case "$app" in
    *beta*|*Beta*) return 0 ;;
  esac
  return 1
}

# Returns 0 if version major >= MIN_MAJOR.
version_major_ok() {
  local ver="$1"
  local major
  major="$(printf '%s' "$ver" | awk -F. '{print $1+0}')"
  [[ "$major" -ge "$MIN_MAJOR" ]]
}

# Numeric compare a.b.c >= x.y.z (missing parts = 0).
version_ge() {
  local left="$1"
  local right="$2"
  python3 - "$left" "$right" <<'PY'
import sys
def parts(s):
    out = []
    for p in s.split("."):
        try:
            out.append(int(p))
        except ValueError:
            out.append(0)
    while len(out) < 3:
        out.append(0)
    return out[:3]
a, b = parts(sys.argv[1]), parts(sys.argv[2])
sys.exit(0 if a >= b else 1)
PY
}

list_installed_xcodes() {
  echo "Installed Xcode.app bundles under /Applications:"
  local found=0
  for app in /Applications/Xcode*.app; do
    [[ -d "$app" ]] || continue
    found=1
    ver="$(read_xcode_short_version "$app" 2>/dev/null || echo "?")"
    echo "  $app  (CFBundleShortVersionString=$ver)"
  done
  if [[ "$found" -eq 0 ]]; then
    echo "  (none)"
  fi
}

print_selected_toolchain() {
  echo "---- selected toolchain ----"
  if command -v xcodebuild >/dev/null 2>&1; then
    xcodebuild -version || true
    echo "appletvos SDK:"
    xcodebuild -sdk appletvos -version 2>/dev/null || xcrun --sdk appletvos --show-sdk-version 2>/dev/null || echo "(unavailable)"
  else
    echo "error: xcodebuild not on PATH after selection" >&2
    return 1
  fi
}

# Current DEVELOPER_DIR / xcode-select path.
current_xcode_app() {
  if command -v xcode-select >/dev/null 2>&1; then
    local path
    path="$(xcode-select -p 2>/dev/null || true)"
    if [[ -n "$path" ]]; then
      # .../Xcode.app/Contents/Developer → strip /Contents/Developer
      printf '%s\n' "${path%/Contents/Developer}"
      return 0
    fi
  fi
  return 1
}

# If the currently selected Xcode already satisfies the requirement, keep it
# (Codemagic pins via `xcode:` — do not switch).
if cur="$(current_xcode_app 2>/dev/null || true)" && [[ -n "${cur:-}" && -d "$cur" ]]; then
  cur_ver="$(read_xcode_short_version "$cur" 2>/dev/null || true)"
  if [[ -n "${cur_ver:-}" ]] && version_major_ok "$cur_ver" && ! is_beta_app "$cur"; then
    echo "Current Xcode already suitable: $cur ($cur_ver) — leaving selection unchanged"
    print_selected_toolchain
    exit 0
  fi
  echo "Current Xcode not suitable for Englobed (path=${cur:-unknown} ver=${cur_ver:-unknown}); searching /Applications..."
fi

best_app=""
best_ver=""

for app in /Applications/Xcode*.app; do
  [[ -d "$app" ]] || continue
  if is_beta_app "$app"; then
    echo "skip beta: $app"
    continue
  fi
  ver="$(read_xcode_short_version "$app" || true)"
  if [[ -z "${ver:-}" ]]; then
    echo "skip (no version.plist): $app"
    continue
  fi
  if ! version_major_ok "$ver"; then
    echo "skip (major < $MIN_MAJOR): $app ($ver)"
    continue
  fi
  if [[ -z "$best_app" ]] || version_ge "$ver" "$best_ver"; then
    best_app="$app"
    best_ver="$ver"
  fi
done

if [[ -z "$best_app" ]]; then
  list_installed_xcodes
  echo "$REQUIRED_MSG" >&2
  exit 1
fi

echo "Selecting $best_app ($best_ver)"
if command -v sudo >/dev/null 2>&1; then
  sudo xcode-select -s "$best_app/Contents/Developer"
else
  xcode-select -s "$best_app/Contents/Developer"
fi

print_selected_toolchain
exit 0
