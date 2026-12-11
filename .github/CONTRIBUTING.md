# Contributing to Englobed

Englobed is a **tvOS-only** Apple TV client (Stremio + IPTV + Twitch), forked
from Plozz (GPL-3.0). One PR, one focused change. Follow [CLAUDE.md](../CLAUDE.md)
and [AGENTS.md](../AGENTS.md): execute one requested prompt at a time, then stop.

## Scope

**In:** tvOS, Stremio (HTTP streams), IPTV (M3U + XMLTV), Twitch (device-code
OAuth, HLS, IRC chat). Shared behavior lives in `Feature*Core` / core / runtime.

**Out:** iOS/iPadOS, Plex/Jellyfin/Emby/Silo, network shares, music, trackers,
Seerr, native torrent, new dependencies without an explicit ask, secrets in
logs/commits. Sideload delivery only (no TestFlight / App Store / fastlane as
the Englobed path).

## Setup

- macOS with Xcode matching CI when available; [XcodeGen](https://github.com/yonaskolb/XcodeGen).
- Generate the project (do not commit the generated Xcode project):

```bash
tools/generate-project.sh
open Plozz.xcodeproj   # name may change during migration
```

`project.yml` and `Package.swift` are authoritative. Optional secrets belong in
gitignored local config (`TWITCH_CLIENT_ID`, `TMDB_BEARER_TOKEN`, …) — never
commit them.

## Unsigned IPA

```bash
# Planned Englobed path (migration):
scripts/make-ipa.sh

# Existing Plozz helper still in tree:
tools/build-unsigned-ipa.sh tvos
```

Outputs are **unsigned**. Signing for sideload (e.g. Signulous) and Codemagic
CI are maintainer-owned. Do not treat a local IPA as a release.

## Tests

Prefer the smallest check that covers the risk. Module packages:

```bash
swift test --package-path <path-to-package>
```

When Apple runners are available, existing `tools/run-tests.sh` helpers may
still apply to leftover Plozz suites. Do not call a partial or skipped run a
full pass. Docs-only changes need no app build.

## Coding norms (from CLAUDE.md)

- Files ideally under ~500 lines.
- In views: `.task(id:)` rather than bare `Task { }`.
- No `UserDefaults` (or equivalent) reads/writes inside a `body`.
- Preserve focus, accessibility, hero/navigation continuity, profile boundaries.
- Preserve contribution credit and copyright notices when adopting work; update
  [CONTRIBUTORS.md](../CONTRIBUTORS.md) for merged community PRs.

## PR checklist

1. Explain behavior change and Englobed scope impact.
2. List commands run and results; note anything not verified without a tvOS
   build.
3. Keep secrets out of the diff, logs, and fixtures.
4. Link existing issues with `Refs #N` in the fixing commit when applicable.

End each agent prompt with: files changed, tests/results, unverified for lack
of tvOS build, remaining risks — then stop.
