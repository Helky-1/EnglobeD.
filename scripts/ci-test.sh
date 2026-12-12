#!/usr/bin/env bash
# Run Englobed package-level swift tests without stopping at the first failure.
# Writes build/test-summary.txt. Exit 1 only when TESTS_BLOCKING=1 and a suite failed.
#
# TESTS_BLOCKING default:
#   1 if RELEASE_TAG is set, or CM_TAG / GITHUB_REF looks like a v* tag
#   0 otherwise
set -euo pipefail

cd "$(dirname "$0")/.."

mkdir -p build
SUMMARY="build/test-summary.txt"
: > "$SUMMARY"

is_release_tag_context() {
  if [[ -n "${RELEASE_TAG:-}" ]]; then
    return 0
  fi
  if [[ -n "${CM_TAG:-}" ]]; then
    case "$CM_TAG" in
      v*) return 0 ;;
    esac
  fi
  if [[ -n "${GITHUB_REF:-}" ]]; then
    case "$GITHUB_REF" in
      refs/tags/v*) return 0 ;;
    esac
  fi
  return 1
}

if [[ -z "${TESTS_BLOCKING:-}" ]]; then
  if is_release_tag_context; then
    TESTS_BLOCKING=1
  else
    TESTS_BLOCKING=0
  fi
fi

echo "==> ci-test: TESTS_BLOCKING=$TESTS_BLOCKING"

# Prompt suite list. Paths missing from this checkout are recorded as SKIP
# (Englobed currently ships StremioKit + TwitchKit under Packages/; EnglobeDCore
# and IPTVKit are reserved names for future/local packages).
# Format: display_name|relative_package_path
PACKAGE_SPECS="EnglobeDCore|Packages/EnglobeDCore
StremioKit|Packages/StremioKit
IPTVKit|Packages/IPTVKit
TwitchKit|Packages/TwitchKit"

ANY_FAIL=0
RAN=0

emit_gha_warning() {
  local msg="$1"
  if [[ -n "${GITHUB_ACTIONS:-}" ]]; then
    echo "::warning::$msg"
  else
    echo "warning: $msg" >&2
  fi
}

extract_test_count() {
  local log="$1"
  # Prefer the last "Executed N tests" line from swift test / XCTest.
  local line
  line="$(grep -E 'Executed [0-9]+ test' "$log" 2>/dev/null | tail -1 || true)"
  if [[ -n "$line" ]]; then
    printf '%s' "$line" | sed -n 's/.*Executed \([0-9][0-9]*\) tests.*/\1/p'
  fi
}

run_one() {
  local name="$1"
  local path="$2"
  local log elapsed status count start end
  log="$(mktemp "${TMPDIR:-/tmp}/ci-test-${name}.XXXXXX")"

  if [[ ! -f "$path/Package.swift" ]]; then
    echo "$name SKIP (no Package.swift at $path)" | tee -a "$SUMMARY"
    echo "info: skipping $name — $path not present in this checkout"
    rm -f "$log"
    return 0
  fi

  RAN=$((RAN + 1))
  echo "---- swift test --package-path $path ($name) ----"
  start="$(date +%s)"
  set +e
  swift test --package-path "$path" >"$log" 2>&1
  status=$?
  set -e
  end="$(date +%s)"
  elapsed=$((end - start))
  count="$(extract_test_count "$log" || true)"
  # Always stream the log for CI visibility.
  cat "$log"

  if [[ "$status" -eq 0 ]]; then
    if [[ -n "${count:-}" ]]; then
      echo "$name PASS ${elapsed}s tests=${count}" | tee -a "$SUMMARY"
    else
      echo "$name PASS ${elapsed}s" | tee -a "$SUMMARY"
    fi
  else
    ANY_FAIL=1
    if [[ -n "${count:-}" ]]; then
      echo "$name FAIL ${elapsed}s tests=${count}" | tee -a "$SUMMARY"
    else
      echo "$name FAIL ${elapsed}s" | tee -a "$SUMMARY"
    fi
  fi
  rm -f "$log"
}

# Iterate without a pipe so ANY_FAIL/RAN persist (bash 3.2 + set -e).
SPEC_FILE="$(mktemp "${TMPDIR:-/tmp}/ci-test-specs.XXXXXX")"
printf '%s\n' "$PACKAGE_SPECS" > "$SPEC_FILE"
while IFS= read -r spec; do
  [[ -z "$spec" ]] && continue
  name="${spec%%|*}"
  path="${spec#*|}"
  run_one "$name" "$path"
done < "$SPEC_FILE"
rm -f "$SPEC_FILE"

echo ""
echo "==== test summary (TESTS_BLOCKING=$TESTS_BLOCKING) ===="
cat "$SUMMARY"
echo "packages executed: $RAN"

if [[ "$ANY_FAIL" -ne 0 ]]; then
  emit_gha_warning "One or more swift test suites failed (see build/test-summary.txt)"
  if [[ "$TESTS_BLOCKING" == "1" ]]; then
    echo "error: TESTS_BLOCKING=1 — failing the job" >&2
    exit 1
  fi
  echo "info: TESTS_BLOCKING=0 — continuing (IPA may still be built)"
  exit 0
fi

echo "ok: all executed suites passed"
exit 0
