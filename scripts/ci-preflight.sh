#!/usr/bin/env bash
# Fast, offline CI preflight for Englobed (Codemagic + GitHub Actions).
# Checks package pins, XcodeGen, Info.plist keys, CLAUDE.md Jellyfin ban under
# Sources/ App/ TopShelf/ (allowlisted residuals), Package product consumers,
# and warns on Swift files over ~500 lines.
set -euo pipefail

cd "$(dirname "$0")/.."

ROOT="$(pwd)"
FEATURES_PKG="Packages/AetherEngineFeatures/Package.swift"
HEIGHTS_PKG="Packages/AetherEngineHeights/Package.swift"
FAILED=0

echo "==> ci-preflight: Englobed"

extract_exact_version() {
  local file="$1"
  if [[ ! -f "$file" ]]; then
    return 1
  fi
  # First exact: "x.y.z" pin in the Package.swift (AetherEngine).
  sed -n 's/.*exact:[[:space:]]*"\([0-9][0-9]*\.[0-9][0-9]*\.[0-9][0-9]*\)".*/\1/p' "$file" | head -1
}

# --- (a) AetherEngineFeatures (+ Heights when present) share the same exact pin ---
if [[ ! -f "$FEATURES_PKG" ]]; then
  echo "error: missing $FEATURES_PKG" >&2
  exit 1
fi

FEATURES_VER="$(extract_exact_version "$FEATURES_PKG" || true)"
if [[ -z "${FEATURES_VER:-}" ]]; then
  echo "error: could not read exact: \"x.y.z\" from $FEATURES_PKG" >&2
  exit 1
fi
echo "AetherEngineFeatures exact pin: $FEATURES_VER"

if [[ -f "$HEIGHTS_PKG" ]]; then
  HEIGHTS_VER="$(extract_exact_version "$HEIGHTS_PKG" || true)"
  if [[ -z "${HEIGHTS_VER:-}" ]]; then
    echo "error: could not read exact: \"x.y.z\" from $HEIGHTS_PKG" >&2
    exit 1
  fi
  echo "AetherEngineHeights exact pin: $HEIGHTS_VER"
  if [[ "$FEATURES_VER" != "$HEIGHTS_VER" ]]; then
    echo "error: AetherEngineFeatures ($FEATURES_VER) and AetherEngineHeights ($HEIGHTS_VER) must share the same exact pin" >&2
    exit 1
  fi
  echo "Features/Heights pins match ($FEATURES_VER)"
else
  echo "info: Packages/AetherEngineHeights absent — dual-pin check skipped (Features only: $FEATURES_VER)"
fi

# --- (b) Same version mentioned in README / project.yml (warn only) ---
for doc in README.md project.yml; do
  if [[ ! -f "$doc" ]]; then
    echo "warning: $doc missing — cannot cross-check AetherEngine version" >&2
    continue
  fi
  if grep -Eq "AetherEngine[[:space:]]+$FEATURES_VER|$FEATURES_VER" "$doc"; then
    echo "ok: $doc mentions $FEATURES_VER"
  else
    echo "warning: $doc does not mention AetherEngine pin $FEATURES_VER" >&2
  fi
done

# --- (c) xcodegen available + generate succeeds (generated project is gitignored) ---
if ! command -v xcodegen >/dev/null 2>&1; then
  echo "error: xcodegen not found on PATH — install it before preflight (e.g. brew install xcodegen)" >&2
  exit 1
fi
echo "xcodegen: $(command -v xcodegen)"

# Prefer the repo helper so bundle-id / build-number exports stay consistent.
if [[ -x tools/generate-project.sh ]]; then
  tools/generate-project.sh
else
  xcodegen generate
fi

if [[ ! -d Englobed.xcodeproj ]]; then
  echo "error: xcodegen did not produce Englobed.xcodeproj" >&2
  exit 1
fi
echo "ok: Englobed.xcodeproj generated"

# --- (d) Expected Info.plist keys present in project.yml ---
for key in TwitchClientID TMDBBearerToken NSAppTransportSecurity; do
  if grep -q "$key" project.yml; then
    echo "ok: project.yml contains $key"
  else
    echo "error: project.yml missing expected Info.plist key '$key'" >&2
    FAILED=1
  fi
done

# --- (e) CLAUDE.md ban: no *new* Jellyfin under Sources/ App/ TopShelf/ ---
# Historical residuals remain on the allowlist until living-OOS cleanup removes
# them. Packages/ is local SwiftPM (StremioKit/TwitchKit/Aether*) — not scanned
# here; TV/ no longer exists in this tree.
ALLOWLIST="scripts/ci-preflight-jellyfin-allowlist.txt"
if [[ ! -f "$ALLOWLIST" ]]; then
  echo "error: missing $ALLOWLIST" >&2
  FAILED=1
else
  jellyfin_hits="$(mktemp "${TMPDIR:-/tmp}/ci-preflight-jellyfin.XXXXXX")"
  jellyfin_new="$(mktemp "${TMPDIR:-/tmp}/ci-preflight-jellyfin-new.XXXXXX")"
  : > "$jellyfin_hits"
  : > "$jellyfin_new"
  for dir in Sources App TopShelf; do
    if [[ ! -d "$dir" ]]; then
      continue
    fi
    find "$dir" -type f ! -name '*.md' -print 2>/dev/null \
      | LC_ALL=C sort > "${jellyfin_hits}.files" || true
    while IFS= read -r f; do
      [[ -z "$f" ]] && continue
      if grep -q 'Jellyfin' "$f" 2>/dev/null; then
        printf '%s\n' "$f" >> "$jellyfin_hits"
      fi
    done < "${jellyfin_hits}.files"
    rm -f "${jellyfin_hits}.files"
  done
  # Paths on the allowlist (comments stripped).
  allow_paths="$(mktemp "${TMPDIR:-/tmp}/ci-preflight-jellyfin-allow.XXXXXX")"
  grep -v '^[[:space:]]*#' "$ALLOWLIST" | grep -v '^[[:space:]]*$' | LC_ALL=C sort -u > "$allow_paths"
  if [[ -s "$jellyfin_hits" ]]; then
    while IFS= read -r f; do
      [[ -z "$f" ]] && continue
      if ! grep -Fxq "$f" "$allow_paths"; then
        printf '%s\n' "$f" >> "$jellyfin_new"
      fi
    done < "$jellyfin_hits"
  fi
  residual_count="$(grep -c . "$jellyfin_hits" 2>/dev/null || echo 0)"
  if [[ -s "$jellyfin_new" ]]; then
    echo "error: Jellyfin references under Sources/ App/ TopShelf/ not on $ALLOWLIST:" >&2
    cat "$jellyfin_new" >&2
    FAILED=1
  else
    echo "ok: no new Jellyfin hits outside allowlist (${residual_count} residual path(s) listed)"
  fi
  rm -f "$jellyfin_hits" "$jellyfin_new" "$allow_paths"
fi

# --- (f) Package.swift library products must have a consumer ---
# A product is consumed if project.yml references it as `product: Name`, or
# another Package.swift target lists `"Name"` among its dependencies.
if [[ -f Package.swift ]]; then
  product_orphans="$(python3 - <<'PY'
import re
from pathlib import Path
pkg = Path("Package.swift").read_text()
yml = Path("project.yml").read_text() if Path("project.yml").exists() else ""
products = re.findall(r'\.library\(\s*name:\s*"([^"]+)"', pkg)
yml_products = set(re.findall(r"product:\s*([A-Za-z0-9_]+)", yml))
dep_names = set()
for block in re.finditer(r"dependencies:\s*\[(.*?)\]", pkg, re.S):
    dep_names.update(re.findall(r'"([A-Za-z0-9_]+)"', block.group(1)))
orphans = [name for name in products if name not in yml_products and name not in dep_names]
print("\n".join(orphans))
PY
)"
  if [[ -n "${product_orphans}" ]]; then
    echo "error: Package.swift library products with no project.yml product: or target dependency consumer:" >&2
    printf '%s\n' "$product_orphans" >&2
    FAILED=1
  else
    echo "ok: every Package.swift library product has a consumer"
  fi
else
  echo "error: Package.swift missing" >&2
  FAILED=1
fi

# --- (g) Swift files > 500 lines (warn only) ---
echo "info: Swift sources over 500 lines (warning only):"
found_long=0
long_list="$(mktemp "${TMPDIR:-/tmp}/ci-preflight-long.XXXXXX")"
find Sources Packages App TopShelf -name '*.swift' -type f 2>/dev/null | LC_ALL=C sort > "$long_list" || true
while IFS= read -r f; do
  [[ -z "$f" ]] && continue
  lines="$(wc -l < "$f" | tr -d ' ')"
  if [[ "$lines" -gt 500 ]]; then
    echo "  warning: $f ($lines lines)" >&2
    found_long=1
  fi
done < "$long_list"
rm -f "$long_list"
if [[ "$found_long" -eq 0 ]]; then
  echo "  (none)"
fi

if [[ "$FAILED" -ne 0 ]]; then
  echo "error: ci-preflight failed" >&2
  exit 1
fi

echo "==> ci-preflight: OK (cwd=$ROOT)"
exit 0
