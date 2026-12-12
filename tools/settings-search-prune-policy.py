#!/usr/bin/env python3
"""Prune Englobed-stale entries from settings-search-coverage.json.

Removes roots/types and file paths that no longer exist after the tvOS-only cut
(AppShelliOS, PlozziOS*, Mobile*, Music*, …). Writes the policy in place.
"""

from __future__ import annotations

import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
POLICY = ROOT / "tools/settings-search-coverage.json"


def type_names(sources: Path) -> set[str]:
    names: set[str] = set()
    pat = re.compile(r"\b(?:struct|class|enum|actor)\s+([A-Za-z_][A-Za-z0-9_]*)")
    for path in sources.rglob("*.swift"):
        names.update(pat.findall(path.read_text(encoding="utf-8", errors="ignore")))
    return names


def main() -> int:
    policy = json.loads(POLICY.read_text(encoding="utf-8"))
    names = type_names(ROOT / "Sources")
    before_roots = len(policy.get("roots", []))
    policy["roots"] = [root for root in policy.get("roots", []) if root in names]
    before_files = len(policy.get("files", []))
    policy["files"] = [path for path in policy.get("files", []) if (ROOT / path).is_file()]
    # Drop exclusions that point at deleted files.
    exclusions = policy.get("exclusions", {})
    policy["exclusions"] = {
        key: value
        for key, value in exclusions.items()
        if (ROOT / key.split("|", 1)[0]).is_file()
    }
    POLICY.write_text(json.dumps(policy, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(
        f"Pruned settings-search policy: roots {before_roots}→{len(policy['roots'])}, "
        f"files {before_files}→{len(policy['files'])}, "
        f"exclusions {len(exclusions)}→{len(policy['exclusions'])}"
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
