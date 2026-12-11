# Englobed gutting report

Phases 1–2 removed leaf modules; phase **2 simplification** narrows runtime behavior to IPTV-first Englobed. Verification on this runner is **grep + Package.swift/project.yml coherence only** — no tvOS build.

## Dependency graph (before leaf removals)

See git history before `2b`–`2f` for the full pre-gutting graph (providers, transports, trackers, sync, music, downloads).

### SwiftPM products (after phases 1–2 + simplification)

- `CoreModels`, `CoreNetworking`, `CoreUI`, `CoreSecureStore`, `HeroUI`, `MetadataKit`
- `FeatureDiscoveryCore`, `FeatureDiscovery`
- `ProviderIPTV`
- `RatingsService`, `OpenSubtitlesService`
- `FeatureAuthCore`, `FeatureAuth`
- `FeatureHomeCore`, `FeatureHome`
- `FeatureSearchCore`, `FeatureSearch`
- `FeaturePlayback`, `EnginePlozzigen`
- `FeatureLiveTVCore`, `FeatureLiveTV`
- `FeatureSettings`, `FeatureProfiles`
- `FeatureWatchlistCore`
- `TopShelfKit`, `NavigationUpdateLink`
- `AppRuntime`, `AppShell`

### Import edges (after — high level)

| Module | Imports (internal) | Imported by |
| --- | --- | --- |
| `AppShell` | `AppRuntime`, `CoreModels`, `CoreNetworking`, `CoreSecureStore`, `CoreUI`, `EnginePlozzigen`, `FeatureAuth`, `FeatureDiscovery`, `FeatureDiscoveryCore`, `FeatureHome`, `FeatureHomeCore`, `FeatureLiveTV`, `FeaturePlayback`, `FeatureSearch`, `FeatureSettings`, `FeatureProfiles`, `FeatureWatchlistCore`, `MetadataKit`, `RatingsService`, `TopShelfKit` | — |
| `AppRuntime` | `CoreModels`, `CoreNetworking`, `CoreUI`, `CoreSecureStore`, `FeatureAuthCore`, `FeatureHomeCore`, `FeatureLiveTVCore`, `FeaturePlayback`, `FeatureWatchlistCore`, `MetadataKit`, `ProviderIPTV`, `RatingsService` | `AppShell` |
| `FeatureAuth` | `CoreModels`, `CoreUI`, `FeatureAuthCore` | `AppShell` |
| `FeatureAuthCore` | `CoreModels`, `CoreNetworking`, `CoreSecureStore`, `ProviderIPTV` | `AppRuntime`, `AppShell`, `FeatureAuth` |
| `FeatureSettings` | `CoreModels`, `CoreUI`, `CoreNetworking`, `FeatureProfiles`, `OpenSubtitlesService` | `AppShell` |

Removed modules no longer appear in `Package.swift` (providers except IPTV, all `MediaTransport*`, trackers, Seerr/PublicMetaDB, sync, music, downloads, share onboarding).

## Deleted modules (phases 1–2)

- **Trackers**: `TraktService`, `SimklService`, `AniListService`, `MALService`, `LastFmService`, `WetrakrService`, `CoreTrackerAuth`
- **Seerr / public DB**: `SeerService`, `PublicMetaDBService`
- **Shares / transports**: `ProviderShare`, `FeatureShareOnboarding`, `MediaTransportCore` and FTP/HTTP/NFS/SFTP/SMB/WebDAV, `TransportNFS`
- **Managed providers**: `ProviderPlex`, `ProviderJellyfin`, `ProviderSilo`, `ProviderSubsonic`
- **Music / downloads / sync / disc**: `FeatureMusic`, `MediaDownloads`, `FeatureSyncCloud`, `FeatureSyncSetup`, `DiscNavigation`, crash reporting delivery

## Phase 2 simplification (behavior)

| Area | Change |
| --- | --- |
| `ProviderKind` | `iptv` functional; `stremio` / `twitch` empty stubs with `// TODO(Englobed)`; legacy raw values fail Codable decode |
| `MediaProvider` | Protocol unchanged; `ManagedProviderRegistry` registers IPTV only |
| `FeatureAuth` | Server sign-in removed; `AuthView` connection skeleton; IPTV via `IPTVSignInView` / `AddAccountView` |
| `FeatureHome` | Empty-state copy points at IPTV in Settings |
| `AppShell` | Tabs/rail: **Accueil**, **Live TV**, **Réglages** (`NavigationDestinationDefaults.englobedTabBar()`) |
| `FeatureSettings` | Profile categories: playback, subtitles, appearance, Live TV, language; household iCloud/metadata/top-shelf rows hidden |

## `TODO(Englobed)` markers

- `ProviderKind.stremio` / `.twitch` — no factory, no onboarding path
- `ManagedAuthenticatedHTTPResolver` — non-IPTV authenticated HTTP
- `ServerDetailView` — placeholder footer for stub providers

## Compilation risks

1. **Tests** still reference retired `ProviderKind` cases and deleted modules; focused app-target build not run here.
2. **Persisted data** with `jellyfin`/`plex`/… provider strings will fail decode until cleared.
3. **Mechanical provider rewrites** in Sources may leave dead server UI paths (Settings server detail, Plex Home helpers) linked but not surfaced in Englobed chrome.
4. **Settings search index** may still list removed routes until index entries are pruned.
5. **FeatureDiscovery** server picker remains compiled; LAN discovery is effectively inert for Englobed onboarding (IPTV-only chooser).

## After each removal

| Commit | Summary |
| --- | --- |
| `2 Simplify ProviderKind Auth Home Shell Settings` | IPTV-only provider enum + shell/settings/home/auth simplifications; gutting report updated |


## Phase 1 commits

| Commit | Summary |
| --- | --- |
| `1.1` | Remove iOS/iPadOS targets, AppShelliOS, flatten platform `#if` |
| `1.2` | Product Englobed, `BUNDLE_ID`/`com.englobed.tv`, Top Shelf `<bundle>.TopShelf` |
| `1.3` | Drop DEVELOPMENT_TEAM / Automatic signing; App Group only for Top Shelf |
| `1.4` | Remove fastlane, Sentry/CrashReporting, pairing-links, TestFlight bake |
| `1.5` | `scripts/make-ipa.sh` + `codemagic.yaml` workflow `englobed-tvos` |
| `1.6` | Remove local AetherEngine ASS frame patch (`PLOZZ_FRAME_ASS`) |

## Phase 2 module commits

| Commit | Summary |
| --- | --- |
| `2a` | Trackers (+ `TrackerHistorySyncController`) |
| `2b` | `SeerService`, `PublicMetaDBService` |
| `2c` | Shares + media transports (+ SMBClient dep) |
| `2d` | `ProviderPlex` / Jellyfin / Silo / Subsonic |
| `2e` | Music, downloads, sync, disc / Libbluray |
| `2f` | AppShelliOS remnant comment scrub |
| `2 simplify` | ProviderKind / Auth / Home / Shell / Settings |

## Signulous / Top Shelf risk

App Group `group.com.englobed.tv` is required for Top Shelf snapshot handoff. Enterprise/wildcard profiles often omit App Groups → empty Top Shelf; playback unaffected. No Team-ID Keychain access groups remain in CoreSecureStore.

