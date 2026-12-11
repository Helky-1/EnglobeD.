# Englobed gutting report

Generated during phases 1–2. Verification is **grep + Package.swift/project.yml coherence only** — no tvOS build on this runner.

## Dependency graph (before leaf removals)

### SwiftPM products

- `CoreModels`
- `CoreNetworking`
- `CoreUI`
- `MetadataKit`
- `FeatureDiscoveryCore`
- `FeatureDiscovery`
- `ProviderJellyfin`
- `ProviderSilo`
- `ProviderSubsonic`
- `ProviderIPTV`
- `ProviderPlex`
- `ProviderShare`
- `RatingsService`
- `TraktService`
- `CoreTrackerAuth`
- `WetrakrService`
- `PublicMetaDBService`
- `SeerService`
- `SimklService`
- `AniListService`
- `MALService`
- `LastFmService`
- `CoreSecureStore`
- `FeatureAuthCore`
- `FeatureAuth`
- `FeatureHomeCore`
- `FeatureHome`
- `FeatureSearchCore`
- `FeaturePlayback`
- `EnginePlozzigen`
- `FeatureSearch`
- `FeatureLiveTVCore`
- `FeatureLiveTV`
- `FeatureSettings`
- `FeatureProfiles`
- `FeatureWatchlistCore`
- `FeatureSyncSetup`
- `FeatureSyncCloud`
- `FeatureMusic`
- `TopShelfKit`
- `MediaDownloads`
- `MediaTransportCore`
- `MediaTransportHTTP`
- `MediaTransportSMB`
- `MediaTransportWebDAV`
- `MediaTransportSFTP`
- `TransportNFS`
- `MediaTransportNFS`
- `AppRuntime`
- `AppShell`

### Import edges (Sources → Sources)

| Module | Imports (internal) | Imported by |
| --- | --- | --- |
| `AniListService` | `CoreModels`, `CoreNetworking`, `CoreSecureStore` | `AppShell`, `FeatureSettings` |
| `AppRuntime` | `CoreModels`, `CoreNetworking`, `CoreSecureStore`, `CoreUI`, `FeatureAuthCore`, `FeatureHomeCore`, `FeatureLiveTVCore`, `FeaturePlayback`, `FeatureSyncCloud`, `FeatureWatchlistCore`, `MediaTransportCore`, `MediaTransportFTP`, `MediaTransportHTTP`, `MediaTransportNFS`, `MediaTransportSFTP`, `MediaTransportSMB`, `MediaTransportWebDAV`, `MetadataKit`, `ProviderIPTV`, `ProviderJellyfin`, `ProviderPlex`, `ProviderShare`, `ProviderSilo`, `ProviderSubsonic`, `PublicMetaDBService`, `RatingsService`, `SeerService`, `TraktService` | `AppShell`, `FeatureShareOnboarding` |
| `AppShell` | `AniListService`, `AppRuntime`, `CoreModels`, `CoreNetworking`, `CoreSecureStore`, `CoreUI`, `EnginePlozzigen`, `FeatureAuth`, `FeatureAuthCore`, `FeatureDiscovery`, `FeatureDiscoveryCore`, `FeatureHome`, `FeatureHomeCore`, `FeatureLiveTV`, `FeatureLiveTVCore`, `FeatureMusic`, `FeaturePlayback`, `FeatureProfiles`, `FeatureSearch`, `FeatureSettings`, `FeatureShareOnboarding`, `FeatureSyncCloud`, `FeatureSyncSetup`, `FeatureWatchlistCore`, `LastFmService`, `MALService`, `MediaDownloads`, `MediaTransportCore`, `MediaTransportFTP`, `MediaTransportHTTP`, `MediaTransportNFS`, `MediaTransportSFTP`, `MediaTransportSMB`, `MediaTransportWebDAV`, `MetadataKit`, `ProviderJellyfin`, `ProviderPlex`, `ProviderShare`, `ProviderSilo`, `PublicMetaDBService`, `RatingsService`, `SeerService`, `SimklService`, `TopShelfKit`, `TraktService`, `WetrakrService` | — |
| `CoreModels` | — | `AniListService`, `AppRuntime`, `AppShell`, `CoreNetworking`, `CoreSecureStore`, `CoreTrackerAuth`, `CoreUI`, `EnginePlozzigen`, `FeatureAuth`, `FeatureAuthCore`, `FeatureDiscovery`, `FeatureDiscoveryCore`, `FeatureHome`, `FeatureHomeCore`, `FeatureLiveTV`, `FeatureLiveTVCore`, `FeatureMusic`, `FeaturePlayback`, `FeatureProfiles`, `FeatureSearch`, `FeatureSearchCore`, `FeatureSettings`, `FeatureShareOnboarding`, `FeatureSyncCloud`, `FeatureSyncSetup`, `FeatureWatchlistCore`, `HeroUI`, `LastFmService`, `MALService`, `MediaDownloads`, `MediaTransportCore`, `MediaTransportFTP`, `MediaTransportHTTP`, `MediaTransportNFS`, `MediaTransportSFTP`, `MediaTransportSMB`, `MediaTransportWebDAV`, `MetadataKit`, `OpenSubtitlesService`, `ProviderIPTV`, `ProviderJellyfin`, `ProviderPlex`, `ProviderShare`, `ProviderSilo`, `ProviderSubsonic`, `PublicMetaDBService`, `RatingsService`, `SeerService`, `SimklService`, `TopShelfKit`, `TraktService`, `WetrakrService` |
| `CoreNetworking` | `CoreModels` | `AniListService`, `AppRuntime`, `AppShell`, `CoreTrackerAuth`, `CoreUI`, `EnginePlozzigen`, `FeatureAuthCore`, `FeatureDiscoveryCore`, `FeatureHome`, `FeatureHomeCore`, `FeatureLiveTV`, `FeatureLiveTVCore`, `FeatureMusic`, `FeaturePlayback`, `FeatureSearchCore`, `FeatureSettings`, `FeatureShareOnboarding`, `FeatureSyncCloud`, `FeatureSyncSetup`, `LastFmService`, `MALService`, `MediaTransportHTTP`, `MediaTransportWebDAV`, `MetadataKit`, `OpenSubtitlesService`, `ProviderIPTV`, `ProviderJellyfin`, `ProviderPlex`, `ProviderShare`, `ProviderSilo`, `ProviderSubsonic`, `PublicMetaDBService`, `RatingsService`, `SeerService`, `SimklService`, `TraktService`, `WetrakrService` |
| `CoreSecureStore` | `CoreModels` | `AniListService`, `AppRuntime`, `AppShell`, `CoreTrackerAuth`, `FeatureSyncCloud`, `LastFmService`, `MALService`, `OpenSubtitlesService`, `PublicMetaDBService`, `SimklService` |
| `CoreTrackerAuth` | `CoreModels`, `CoreNetworking`, `CoreSecureStore` | `TraktService`, `WetrakrService` |
| `CoreUI` | `CoreModels`, `CoreNetworking`, `MetadataKit` | `AppRuntime`, `AppShell`, `FeatureAuth`, `FeatureDiscovery`, `FeatureHome`, `FeatureHomeCore`, `FeatureLiveTV`, `FeatureMusic`, `FeaturePlayback`, `FeatureProfiles`, `FeatureSearch`, `FeatureSettings`, `HeroUI` |
| `DiscNavigation` | — | — |
| `EnginePlozzigen` | `CoreModels`, `CoreNetworking`, `FeaturePlayback`, `MediaTransportCore`, `MetadataKit` | `AppShell` |
| `FeatureAuth` | `CoreModels`, `CoreUI`, `FeatureAuthCore`, `ProviderPlex`, `ProviderSilo` | `AppShell` |
| `FeatureAuthCore` | `CoreModels`, `CoreNetworking`, `ProviderIPTV`, `ProviderJellyfin`, `ProviderPlex`, `ProviderSilo`, `ProviderSubsonic` | `AppRuntime`, `AppShell`, `FeatureAuth`, `FeatureShareOnboarding` |
| `FeatureDiscovery` | `CoreModels`, `CoreUI`, `FeatureDiscoveryCore` | `AppShell` |
| `FeatureDiscoveryCore` | `CoreModels`, `CoreNetworking` | `AppShell`, `FeatureDiscovery` |
| `FeatureHome` | `CoreModels`, `CoreNetworking`, `CoreUI`, `FeatureHomeCore`, `HeroUI`, `MetadataKit` | `AppShell` |
| `FeatureHomeCore` | `CoreModels`, `CoreNetworking`, `CoreUI`, `MetadataKit`, `RatingsService` | `AppRuntime`, `AppShell`, `FeatureHome`, `HeroUI` |
| `FeatureLiveTV` | `CoreModels`, `CoreNetworking`, `CoreUI`, `FeatureLiveTVCore` | `AppShell` |
| `FeatureLiveTVCore` | `CoreModels`, `CoreNetworking` | `AppRuntime`, `AppShell`, `FeatureLiveTV` |
| `FeatureMusic` | `CoreModels`, `CoreNetworking`, `CoreUI`, `MetadataKit` | `AppShell` |
| `FeaturePlayback` | `CoreModels`, `CoreNetworking`, `CoreUI`, `MetadataKit`, `OpenSubtitlesService`, `TraktService` | `AppRuntime`, `AppShell`, `EnginePlozzigen` |
| `FeatureProfiles` | `CoreModels`, `CoreUI` | `AppShell`, `FeatureSettings` |
| `FeatureSearch` | `CoreModels`, `CoreUI` | `AppShell` |
| `FeatureSearchCore` | `CoreModels`, `CoreNetworking` | — |
| `FeatureSettings` | `AniListService`, `CoreModels`, `CoreNetworking`, `CoreUI`, `FeatureProfiles`, `LastFmService`, `MALService`, `OpenSubtitlesService`, `PublicMetaDBService`, `SeerService`, `SimklService`, `TraktService`, `WetrakrService` | `AppShell` |
| `FeatureShareOnboarding` | `AppRuntime`, `CoreModels`, `CoreNetworking`, `FeatureAuthCore`, `MediaTransportCore`, `MediaTransportFTP`, `MediaTransportHTTP`, `MediaTransportNFS`, `MediaTransportSFTP`, `MediaTransportSMB`, `MediaTransportWebDAV`, `ProviderShare` | `AppShell` |
| `FeatureSyncCloud` | `CoreModels`, `CoreNetworking`, `CoreSecureStore`, `TraktService` | `AppRuntime`, `AppShell` |
| `FeatureSyncSetup` | `CoreModels`, `CoreNetworking`, `SeerService` | `AppShell` |
| `FeatureWatchlistCore` | `CoreModels` | `AppRuntime`, `AppShell` |
| `HeroUI` | `CoreModels`, `CoreUI`, `FeatureHomeCore`, `MetadataKit` | `FeatureHome` |
| `LastFmService` | `CoreModels`, `CoreNetworking`, `CoreSecureStore` | `AppShell`, `FeatureSettings` |
| `MALService` | `CoreModels`, `CoreNetworking`, `CoreSecureStore` | `AppShell`, `FeatureSettings` |
| `MediaDownloads` | `CoreModels`, `MediaTransportCore` | `AppShell` |
| `MediaTransportCore` | `CoreModels` | `AppRuntime`, `AppShell`, `EnginePlozzigen`, `FeatureShareOnboarding`, `MediaDownloads`, `MediaTransportFTP`, `MediaTransportHTTP`, `MediaTransportNFS`, `MediaTransportSFTP`, `MediaTransportSMB`, `MediaTransportWebDAV`, `ProviderShare` |
| `MediaTransportFTP` | `CoreModels`, `MediaTransportCore` | `AppRuntime`, `AppShell`, `FeatureShareOnboarding` |
| `MediaTransportHTTP` | `CoreModels`, `CoreNetworking`, `MediaTransportCore` | `AppRuntime`, `AppShell`, `FeatureShareOnboarding`, `MediaTransportWebDAV` |
| `MediaTransportNFS` | `CoreModels`, `MediaTransportCore`, `TransportNFS` | `AppRuntime`, `AppShell`, `FeatureShareOnboarding` |
| `MediaTransportSFTP` | `CoreModels`, `MediaTransportCore` | `AppRuntime`, `AppShell`, `FeatureShareOnboarding` |
| `MediaTransportSMB` | `CoreModels`, `MediaTransportCore` | `AppRuntime`, `AppShell`, `FeatureShareOnboarding` |
| `MediaTransportWebDAV` | `CoreModels`, `CoreNetworking`, `MediaTransportCore`, `MediaTransportHTTP` | `AppRuntime`, `AppShell`, `FeatureShareOnboarding` |
| `MetadataKit` | `CoreModels`, `CoreNetworking` | `AppRuntime`, `AppShell`, `CoreUI`, `EnginePlozzigen`, `FeatureHome`, `FeatureHomeCore`, `FeatureMusic`, `FeaturePlayback`, `HeroUI`, `ProviderShare` |
| `NavigationUpdateLink` | — | — |
| `OpenSubtitlesService` | `CoreModels`, `CoreNetworking`, `CoreSecureStore` | `FeaturePlayback`, `FeatureSettings` |
| `ProviderIPTV` | `CoreModels`, `CoreNetworking` | `AppRuntime`, `FeatureAuthCore` |
| `ProviderJellyfin` | `CoreModels`, `CoreNetworking` | `AppRuntime`, `AppShell`, `FeatureAuthCore` |
| `ProviderPlex` | `CoreModels`, `CoreNetworking` | `AppRuntime`, `AppShell`, `FeatureAuth`, `FeatureAuthCore` |
| `ProviderShare` | `CoreModels`, `CoreNetworking`, `MediaTransportCore`, `MetadataKit` | `AppRuntime`, `AppShell`, `FeatureShareOnboarding` |
| `ProviderSilo` | `CoreModels`, `CoreNetworking` | `AppRuntime`, `AppShell`, `FeatureAuth`, `FeatureAuthCore` |
| `ProviderSubsonic` | `CoreModels`, `CoreNetworking` | `AppRuntime`, `FeatureAuthCore` |
| `PublicMetaDBService` | `CoreModels`, `CoreNetworking`, `CoreSecureStore` | `AppRuntime`, `AppShell`, `FeatureSettings` |
| `RatingsService` | `CoreModels`, `CoreNetworking` | `AppRuntime`, `AppShell`, `FeatureHomeCore` |
| `SeerService` | `CoreModels`, `CoreNetworking` | `AppRuntime`, `AppShell`, `FeatureSettings`, `FeatureSyncSetup` |
| `SimklService` | `CoreModels`, `CoreNetworking`, `CoreSecureStore` | `AppShell`, `FeatureSettings` |
| `TopShelfKit` | `CoreModels` | `AppShell` |
| `TraktService` | `CoreModels`, `CoreNetworking`, `CoreTrackerAuth` | `AppRuntime`, `AppShell`, `FeaturePlayback`, `FeatureSettings`, `FeatureSyncCloud` |
| `TransportNFS` | — | `MediaTransportNFS` |
| `WetrakrService` | `CoreModels`, `CoreNetworking`, `CoreTrackerAuth` | `AppShell`, `FeatureSettings` |

### Planned leaf removals

- **a**: `TraktService`, `SimklService`, `AniListService`, `MALService`, `LastFmService`, `WetrakrService`, `CoreTrackerAuth`
- **b**: `SeerService`, `PublicMetaDBService`
- **c**: `ProviderShare`, `FeatureShareOnboarding`, `MediaTransportCore`, `MediaTransportFTP`, `MediaTransportHTTP`, `MediaTransportNFS`, `MediaTransportSFTP`, `MediaTransportSMB`, `MediaTransportWebDAV`, `TransportNFS`
- **d**: `ProviderPlex`, `ProviderJellyfin`, `ProviderSilo`, `ProviderSubsonic`
- **e**: `FeatureMusic`, `MediaDownloads`, `FeatureSyncCloud`, `FeatureSyncSetup`, `DiscNavigation`, `CrashReporting`

### Keep set

`CoreModels`, `CoreNetworking`, `CoreUI`, `CoreSecureStore`, `HeroUI`, `MetadataKit`, `FeaturePlayback`, `EnginePlozzigen`, `ProviderIPTV`, `FeatureLiveTV`, `FeatureLiveTVCore`, `FeatureHome`, `FeatureHomeCore`, `FeatureSearch`, `FeatureSearchCore`, `FeatureSettings`, `FeatureProfiles`, `FeatureAuth`, `FeatureAuthCore`, `FeatureWatchlistCore`, `AppShell`, `AppRuntime`, `TopShelfKit`, `OpenSubtitlesService`, `RatingsService`, `NavigationUpdateLink`

## After each removal

(Filled as commits land.)

