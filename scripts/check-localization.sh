#!/usr/bin/env bash
# Fail if catalogs contain unexpected languages, or if a key has FR without EN
# (or EN without FR) once any localization block is present.
set -euo pipefail
cd "$(dirname "$0")/.."

python3 - <<'PY'
import json
import sys
from pathlib import Path

ALLOWED = {"en", "fr"}
catalogs = [
    Path("App/Resources/Localizable.xcstrings"),
    Path("App/Resources/InfoPlist.xcstrings"),
]
errors = []

for path in catalogs:
    if not path.exists():
        errors.append(f"missing catalog: {path}")
        continue
    data = json.loads(path.read_text())
    if data.get("sourceLanguage", "en") != "en":
        errors.append(f"{path}: sourceLanguage must be 'en'")
    for key, entry in (data.get("strings") or {}).items():
        if not isinstance(entry, dict):
            continue
        locs = entry.get("localizations") or {}
        if not locs:
            continue
        extra = set(locs) - ALLOWED
        if extra:
            errors.append(f"{path}: {key!r} unexpected languages {sorted(extra)}")
            continue
        for need in ("en", "fr"):
            if need not in locs:
                errors.append(f"{path}: {key!r} missing {need}")

if errors:
    print("localization check FAILED:")
    for e in errors[:40]:
        print(" ", e)
    if len(errors) > 40:
        print(f"  … and {len(errors) - 40} more")
    sys.exit(1)

print("localization check OK (en + fr only)")
PY
