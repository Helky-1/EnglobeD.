#!/usr/bin/env bash
# Fast, offline CI preflight for Englobed (Codemagic + GitHub Actions).
# Checks package pins, XcodeGen, Info.plist keys, CLAUDE.md Jellyfin ban in
# TV/ + Packages/, and warns on Swift files over ~500 lines.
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

# --- (e) CLAUDE.md ban: no Jellyfin under TV/ or Packages/ (exclude docs/README) ---
jellyfin_list="$(mktemp "${TMPDIR:-/tmp}/ci-preflight-jellyfin.XXXXXX")"
: > "$jellyfin_list"
for dir in TV Packages; do
  if [[ ! -d "$dir" ]]; then
    continue
  fi
  # Exclude README* and markdown docs under those trees.
  find "$dir" -type f ! -name 'README*' ! -name '*.md' -print 2>/dev/null \
    | LC_ALL=C sort > "${jellyfin_list}.files" || true
  while IFS= read -r f; do
    [[ -z "$f" ]] && continue
    if grep -q 'Jellyfin' "$f" 2>/dev/null; then
      printf '%s\n' "$f" >> "$jellyfin_list"
    fi
  done < "${jellyfin_list}.files"
  rm -f "${jellyfin_list}.files"
done
if [[ -s "$jellyfin_list" ]]; then
  echo "error: Jellyfin references found under TV/ or Packages/ (forbidden by CLAUDE.md):" >&2
  cat "$jellyfin_list" >&2
  rm -f "$jellyfin_list"
  FAILED=1
else
  rm -f "$jellyfin_list"
  echo "ok: no Jellyfin hits in TV/ or Packages/ (non-doc files)"
fi

# --- (f) Swift files > 500 lines (warn only) ---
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
