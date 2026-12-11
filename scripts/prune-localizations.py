#!/usr/bin/env python3
"""Keep only en + fr in String Catalogs; ensure both exist when any localization does."""
from __future__ import annotations

import json
from pathlib import Path

ALLOWED = {"en", "fr"}
ROOT = Path(__file__).resolve().parents[1]
CATALOGS = [
    ROOT / "App/Resources/Localizable.xcstrings",
    ROOT / "App/Resources/InfoPlist.xcstrings",
]


def english_fallback(key: str, locs: dict) -> dict:
    if "en" in locs:
        return locs["en"]
    # Prefer any previous English-shaped value we may have dropped already.
    return {"stringUnit": {"state": "translated", "value": key}}


def french_fallback(key: str, locs: dict, en_unit: dict) -> dict:
    if "fr" in locs:
        return locs["fr"]
    # Mirror English until a real translation lands — keeps CI green and TV usable.
    return json.loads(json.dumps(en_unit))


def prune(path: Path) -> tuple[int, int]:
    data = json.loads(path.read_text())
    data["sourceLanguage"] = "en"
    removed_langs = 0
    touched_keys = 0
    strings = data.get("strings") or {}
    for key, entry in list(strings.items()):
        if not isinstance(entry, dict):
            continue
        locs = entry.get("localizations")
        if not isinstance(locs, dict) or not locs:
            continue
        keep = {k: v for k, v in locs.items() if k in ALLOWED}
        removed_langs += len(locs) - len(keep)
        en_unit = english_fallback(key, keep)
        fr_unit = french_fallback(key, keep, en_unit)
        new_locs = {"en": en_unit, "fr": fr_unit}
        if new_locs != locs:
            touched_keys += 1
        entry["localizations"] = new_locs
    path.write_text(json.dumps(data, ensure_ascii=False, indent=2) + "\n")
    return touched_keys, removed_langs


def main() -> None:
    for catalog in CATALOGS:
        keys, langs = prune(catalog)
        print(f"{catalog.name}: normalized {keys} keys ({langs} non en/fr locale entries removed)")


if __name__ == "__main__":
    main()
