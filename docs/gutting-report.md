# Englobed gutting report (baseline)

Re-baseline of Englobed after phases **1–5** landed on `main` / `phase-1-2-gutting`
(tip tagged `plozz-baseline`). Phases 1–2 removed leaf modules; phases 3–4 added
Stremio/Twitch; phase 5 raised the tvOS floor and finished product chrome.
Verification on this runner is **grep + Package.swift / project.yml coherence** —
no tvOS archive was built for this document.

This prompt originally asked for a tvOS **18.0** floor. **Phase 5 landed first**
and centralized the floor at **26.0** (`Config/version.xcconfig`, `project.yml`,
`Package.swift` `.tvOS(.v26)`). Do **not** revert to 18.0.

## 1. Before graph (historical modules removed in phases 1–2)

Pre-gutting Plozz carried a wide provider / tracker / transport surface. Modules
deleted in phase 2 commits `2a`–`2e` (and related phase-1 cleanup):

| Area | Removed modules |
| --- | --- |
| Trackers | `TraktService`, `SimklService`, `AniListService`, `MALService`, `LastFmService`, `WetrakrService`, `CoreTrackerAuth` (+ `TrackerHistorySyncController`) |
| Public meta / Seerr | `PublicMetaDBService`, `SeerService` |
| Shares / transports | `ProviderShare`, `FeatureShareOnboarding`, `MediaTransportCore`, `MediaTransportFTP`, `MediaTransportHTTP`, `MediaTransportNFS`, `MediaTransportSFTP`, `MediaTransportSMB`, `MediaTransportWebDAV`, `TransportNFS`, SwiftPM `SMBClient` / `AetherEngineSMB` |
| Managed servers | `ProviderPlex`, `ProviderJellyfin`, `ProviderSilo`, `ProviderSubsonic` (Emby lived as Jellyfin-compatible paths) |
| Music / downloads / sync / disc | `FeatureMusic`, `MediaDownloads`, `FeatureSyncCloud`, `FeatureSyncSetup`, `DiscNavigation` (+ Libbluray) |
| Crash / iOS shell | `CrashReporting` / Sentry delivery, `AppShelliOS`, `PlozziOS` |

Phase 1 also dropped iOS/iPadOS targets, fastlane / TestFlight bake paths, pairing
links, and the local AetherEngine ASS frame patch (`PLOZZ_FRAME_ASS`).

## 2. After graph — current `Sources/` modules

Sizes from a line-count audit of `*.swift` under each directory (approximate;
regenerate with a small Python walk when needed).

| Module | ~Swift files | ~Lines | Key dependents (imports this module) |
| --- | --- | --- | --- |
| `CoreModels` | 405 | 78.7k | Nearly every feature / provider / runtime module |
| `CoreUI` | 276 | 57.6k | App shells, home, live TV, settings, playback UI |
| `FeaturePlayback` | 152 | 48.1k | `AppRuntime`, `AppShell`, `EnginePlozzigen` |
| `FeatureHomeCore` | 90 | 29.0k | `FeatureHome`, `HeroUI`, `AppRuntime`, tests |
| `FeatureHome` | 37 | 22.1k | `AppShell` |
| `FeatureSettings` | 100 | 20.5k | `AppShell` |
| `AppShell` | 57 | 19.3k | App target only |
| `FeatureLiveTV` | 52 | 18.3k | `AppShell` |
| `FeatureLiveTVCore` | 49 | 16.7k | `FeatureLiveTV`, `AppRuntime` |
| `AppRuntime` | 56 | 14.4k | `AppShell` |
| `MetadataKit` | 62 | 13.6k | Home / playback / runtime |
| `EnginePlozzigen` | 20 | 6.4k | `AppShell` |
| `ProviderIPTV` | 14 | 6.7k | `FeatureAuthCore`, `AppRuntime` |
| `FeatureWatchlistCore` | 14 | 5.9k | `AppRuntime`, `AppShell` |
| `FeatureProfiles` | 18 | 3.9k | `FeatureSettings`, `AppShell` |
| `CoreNetworking` | 29 | 3.9k | Providers, cores, runtime |
| `FeatureAuthCore` | 10 | 3.6k | `FeatureAuth`, `AppRuntime` |
| `HeroUI` | 6 | 2.0k | `FeatureHome` |
| `TopShelfKit` | 9 | 1.8k | `FeatureHome`, `AppShell`, Top Shelf appex |
| `FeatureSearchCore` | 8 | 1.6k | `FeatureSearch` |
| `FeatureTwitch` | 12 | 1.5k | `AppShell` |
| `ProviderStremio` | 9 | 1.4k | `AppRuntime`, Stremio features |
| `FeatureDiscoveryCore` | 11 | 1.4k | `FeatureDiscovery` |
| `FeatureTwitchCore` | 13 | 1.2k | `FeatureTwitch`, `FeatureSettings` |
| `CoreSecureStore` | 5 | 0.9k | Auth / runtime |
| `FeatureAuth` | 8 | 0.9k | `AppShell` |
| `RatingsService` | 7 | 0.7k | Home / runtime |
| `FeatureStremio` | 9 | 0.6k | `AppShell` |
| `FeatureStremioCore` | 7 | 0.7k | `FeatureStremio` |
| `FeatureSearch` | 3 | 0.5k | `AppShell` |
| `FeatureDiscovery` | 2 | 0.4k | `AppShell` |
| `OpenSubtitlesService` | 1 | 0.2k | `FeaturePlayback`, `FeatureSettings` |
| ~~`NavigationUpdateLink`~~ | — | — | Removed in cleanup Phase 3 (dead ObjC shim; 0 Swift imports / call sites) |

SwiftPM products also expose local packages `StremioKit` and `TwitchKit` under
`Packages/` (not under `Sources/`).

### High-level import edges (after)

| Module | Imports (internal / products) | Imported by |
| --- | --- | --- |
| `AppShell` | `AppRuntime`, cores, `EnginePlozzigen`, auth/home/live/search/settings/profiles/watchlist, `FeatureStremio`, `FeatureTwitch` (+ core), `MetadataKit`, `RatingsService`, `TopShelfKit` | — (app) |
| `AppRuntime` | cores, `FeatureAuthCore`, `FeatureHomeCore`, `FeatureLiveTVCore`, `FeaturePlayback`, `FeatureWatchlistCore`, `ProviderIPTV`, `ProviderStremio`, `MetadataKit`, `RatingsService` | `AppShell` |
| `EnginePlozzigen` | `CoreModels`, `CoreNetworking`, `MetadataKit`, `FeaturePlayback`, product `AetherEngine`, `Libass` | `AppShell` |
| `FeatureSettings` | `CoreModels`, `CoreUI`, `CoreNetworking`, `FeatureProfiles`, `FeatureStremio`, `FeatureTwitch` / `FeatureTwitchCore`, `OpenSubtitlesService`, product `TwitchKit` | `AppShell` |
| `FeatureHome` | `CoreModels`, `CoreNetworking`, `CoreUI`, `FeatureHomeCore`, `HeroUI`, `MetadataKit` | `AppShell` |
| `FeatureSearch` | `CoreModels`, `CoreUI`, `FeatureSearchCore` | `AppShell` |
| `FeatureProfiles` | `CoreModels`, `CoreUI` | `AppShell`, `FeatureSettings` |
| `FeaturePlayback` | `CoreModels`, `CoreNetworking`, `CoreUI`, `MetadataKit`, `OpenSubtitlesService` | `AppRuntime`, `AppShell`, `EnginePlozzigen` |
| `CoreModels` | Apple frameworks only | Almost everything |

## 3. Coupling risks

| Hotspot | Why it matters |
| --- | --- |
| **CoreModels** | Largest shared surface (~79k lines). Provider enums, playback diagnostics, navigation plans, and legacy Plex/Jellyfin *string* helpers still live here even after leaf modules died. Decode of persisted legacy `ProviderKind` raw values fails by design. |
| **AppRuntime** | Wires auth, IPTV + Stremio providers, home/live/watchlist cores, and playback into one composition root. Easy place for accidental reintroduction of removed providers. |
| **AppShell** | Sole UI composition root; imports engine + every feature tab. Tab / rail changes and deep links concentrate here. |
| **FeatureSettings** | Now depends on Twitch (+ Stremio) account UI in addition to profiles / OpenSubtitles — settings regressions hit multiple products. |
| **FeatureHome** | Hero continuity + Top Shelf publishing; large UI surface still coupled to `MetadataKit` / ratings. |
| **FeatureSearch** | Thin shell over `FeatureSearchCore`; phase 5 expanded global search across Stremio / Live TV / Twitch — keep provider-specific query paths out of the shell. |
| **FeatureProfiles** | Shared by Settings; preference stores must stay profile-scoped (see `docs/state-management.md`). |
| **FeaturePlayback** | Engine-agnostic player chrome (~48k lines). Volume Boost / spatial UX still present while fork-only engine APIs are being removed upstream. |
| **EnginePlozzigen** | Only direct `AetherEngine` consumer (via `AetherEngineFeatures` → upstream **7.82.0**). Fork-only APIs removed; migration inventory in `docs/engine-migration-7.82.md`. |

## 4. Entitlements / Info.plist / URL schemes / App Groups / Keychain / IDs / Config / scripts

### Entitlements

- **App** `App/Resources/Plozz.entitlements`: only
  `com.apple.security.application-groups` → `group.com.englobed.tv`.
  No Push, iCloud/CloudKit, ubiquity KVS, Associated Domains, or Team-ID Keychain
  access groups.
- **Top Shelf** `TopShelf/TopShelf.entitlements`: same App Group.
- **Branded** entitlements (`*.branded.entitlements`) are intentionally **empty**
  (side-by-side branch builds cannot share the group).

### Info.plist / URL schemes

- Display name **Englobed**; bundle id from `${BUNDLE_ID}` (default
  `com.englobed.tv` via `tools/generate-project.sh` / Codemagic).
- URL schemes: `plozz`, `$(PRODUCT_BUNDLE_IDENTIFIER).external-player`
  (`CFBundleURLName` `com.englobed.tv.deeplink`).
- Queries: `nativeplayer`, `infuse`, `vlc-x-callback`.
- ATS: `NSAllowsArbitraryLoads` true (LAN / IPTV HTTP).
- Residual tracker / discovery keys still appear in Info.plist / xcconfig
  placeholders (AniList, Last.fm, MAL, Simkl, Trakt, Wetrakr, Bonjour
  `_jellyfin` / `_emby` / `_smb`) even though those modules were removed —
  scrub is out of scope for this baseline doc.

### App Groups / Keychain

- App Group **`group.com.englobed.tv`** — Top Shelf snapshot handoff
  (`TopShelfKit.TopShelfStore.appGroupID`).
- Keychain via `CoreSecureStore` uses service-scoped items; **no**
  Team-ID-scoped Keychain access-group entitlements remain. Top Shelf may use
  the App Group id as a Keychain access group when the container is available.

### `BUNDLE_ID` / `DEVELOPMENT_TEAM`

- `BUNDLE_ID` defaults to `com.englobed.tv`; Top Shelf = `${BUNDLE_ID}.TopShelf`.
- **`DEVELOPMENT_TEAM` is absent** — unsigned Codemagic archive; Signulous
  resigns. `CODE_SIGNING_ALLOWED=NO` in `scripts/make-ipa.sh`.

### `Config/`

| File | Role |
| --- | --- |
| `Config/version.xcconfig` | `TVOS_DEPLOYMENT_TARGET = 26.0`, marketing / build version |
| `Config/Secrets.xcconfig` | Non-secret placeholders / build-time keys (committed template values) |
| `Config/Secrets.local.xcconfig.example` | Local override example (gitignored `*.local.xcconfig`) |

### preBuildScripts

Root `project.yml` has **no** `preBuildScripts` / `postBuildScripts` blocks.
Generation is `tools/generate-project.sh` (XcodeGen + version bake). CI fast-fail
static checks live in `codemagic.yaml` → `scripts/verify-static.py`.

## 5. RISQUE — Top Shelf App Group vs Signulous

**RISQUE:** Enterprise / wildcard Signulous resign profiles often **omit App
Groups**. If `group.com.englobed.tv` is stripped or not granted, Top Shelf cannot
read snapshots and degrades to a static image (playback unaffected). Documented
in entitlements comments and `docs/build-codemagic-signulous.md`. Signulous also
resigns **each embedded Aether\* framework** inside `Frameworks/`.

## 6. tvOS floor

| Prompt / phase | Floor |
| --- | --- |
| Original phase 1–2 prompt | Asked for **18.0** |
| Phase 5 (landed first on this tip) | **26.0** — keep it |

Sources of truth: `Config/version.xcconfig`, `project.yml` `deploymentTarget`,
`Package.swift` platforms, Codemagic notes.

## 7. Engine pin — upstream 7.82.0

Engine migration commits on this branch replaced the brandomoore fork pin:

- `Packages/AetherEngineFeatures` wraps **`superuser404notfound/AetherEngine`**
  **exact 7.82.0** with trait `DolbyVisionFelCurves` (XcodeGen cannot express
  SwiftPM traits; the wrapper owns trait selection).
- Root `Package.swift` depends on product **`AetherEngineFeatures`** (re-exports
  `AetherEngine`). Fork-only APIs were removed from `EnginePlozzigen` /
  `FeaturePlayback` (see `docs/engine-migration-7.82.md`).
- Transitive stack target: FFmpegBuild **4.1.0** / FFmpeg **n9.1**, LibDovi
  **2.2.0**. Confirm pins in the committed `Package.resolved` after resolve.
- Compare playback regressions against tag **`plozz-baseline`** using
  `docs/engine-migration-test-plan.md`.

## 8. `.gitignore`

Exactly one upstream-clone ignore line:

```
reference/
```

(Used for a local AetherEngine / TwitchKit reference tree; never commit.)

## Phase commit map (reference)

### Phase 1

| Commit | Summary |
| --- | --- |
| `1.1` | Remove iOS/iPadOS targets, AppShelliOS, flatten platform `#if` |
| `1.2` | Product Englobed, `BUNDLE_ID`/`com.englobed.tv`, Top Shelf `<bundle>.TopShelf` |
| `1.3` | Drop DEVELOPMENT_TEAM / Automatic signing; App Group only for Top Shelf |
| `1.4` | Remove fastlane, Sentry/CrashReporting, pairing-links, TestFlight bake |
| `1.5` | `scripts/make-ipa.sh` + `codemagic.yaml` workflow `englobed-tvos` |
| `1.6` | Remove local AetherEngine ASS frame patch (`PLOZZ_FRAME_ASS`) |

### Phase 2

| Commit | Summary |
| --- | --- |
| `2a` | Trackers |
| `2b` | `SeerService`, `PublicMetaDBService` |
| `2c` | Shares + media transports (+ SMBClient dep) |
| `2d` | `ProviderPlex` / Jellyfin / Silo / Subsonic |
| `2e` | Music, downloads, sync, disc / Libbluray |
| `2f` | AppShelliOS remnant scrub |
| `2 simplify` | ProviderKind / Auth / Home / Shell / Settings |

### Phases 3–5 (already on tip)

- **3:** StremioKit + ProviderStremio / FeatureStremio\*
- **4:** TwitchKit + FeatureTwitch\*
- **5:** tvOS 26.0, five-tab chrome, Top Shelf degradation, en+fr localization,
  privacy / IPA versioning, cleanup

## Compilation / runtime risks (still open)

1. Tests may still mention retired providers or deleted modules.
2. Persisted library rows with `jellyfin` / `plex` / … strings fail decode until cleared.
3. Info.plist / Bonjour / secret-key placeholders still name removed services.
4. Engine adapter still compiles against fork-only APIs listed in the migration doc.

## Residual legacy strings (post-engine pass)

Static `verify-static.py` is OK. Grep still finds **Plex / Trakt / Simkl** identifiers in
`FeatureProfiles` (PIN reuse / Home user photo helpers) and some comments/fixtures.
These are compile-time leftovers from the earlier gutting waves, not live Englobed
chrome tabs. Track for a later scrub; do not treat as a restored provider.

`tools/disc-menu-lab` and the BD-J/disc runtime helpers were removed in cleanup
Phase 2 (out of Englobed scope; not used by kept CI).

## Cleanup stack (cursor P0–P7)

Follow-up Englobed-only cleanup stacked as `cursor/cleanup-phase0-ab71` …
`cursor/cleanup-phase7-ab71` (PRs #17–#25). Compilation on the agent was
**not** verified; CI is left to the maintainer.

| Phase | Focus | Headline removals |
| --- | --- | --- |
| **P0** | Audit only | `docs/cleanup/manifest.md` (+ JSON) — classes A/B/C/D |
| **P1** | CI héritée | Workflows TestFlight / App Store / Discord / triage / roadmap + tools associés |
| **P2** | tools/scripts | disc-menu-lab, FTP/tracker helpers, orphan shot/localization tools |
| **P3** | Modules morts | `NavigationUpdateLink` + unused Package deps |
| **P4** | Orphelins A | Tracker UI / export, AnimeIDMapper, LRCLIB (~1.5k LOC) |
| **P5** | Vocabulaire vivant (feuilles) | Download UI/actions, MediaDownloadBadge, MediaShareWorkScope |
| **P6** | Tests | `ProviderPlaybackIntegrationTests` + runner ; stubs FocusHost OOS |
| **P7** | Ressources | Logos Plex/Jellyfin/Emby/Silo/Navidrome/AniList/MAL ; `mediaAction.*Download` ; `scripts/localization/` |

### P8 guards (this pass)

- `scripts/ci-preflight.sh` scans **Sources / App / TopShelf** for `Jellyfin`
  (not the obsolete `TV/` + `Packages/` paths). Residual hits are listed in
  `scripts/ci-preflight-jellyfin-allowlist.txt` (~139 paths) so new
  introductions fail CI without failing on unfinished living-OOS scrub.
- Same preflight checks that every `Package.swift` `.library` product has a
  consumer (`project.yml` `product:` or another target dependency).

### Living OOS scrub (post-P8)

Comment-only and user-facing `Jellyfin` strings scrubbed across Sources; Jellyfin
preflight allowlist reduced **139 → 7** paths. Removed unused `SeerrIcon` asset.
Still deferred (not a restore): Profile `plex*` / `seerr*` persisted fields,
`isJellyfinArtworkResourcePath` / discovery parser identifiers, Settings
downloads vocabulary, SongServices marks, DiscPlayback wired in DetailHero/
Player, and ~1k+ other stale xcstrings / ReleaseNotes history.

