# Englobed — Phase 0 cleanup manifest

_Audit only — **aucune suppression**. Date UTC: 2026-12-13. Branche: `cursor/cleanup-phase0-ab71`._

**Compilation: non vérifiée.** Aucune CI n’a été lancée.

Machine-readable twin: [`manifest.json`](manifest.json).

## Méthode

- Atteignabilité **fichier** : déclarations de 1er niveau (`struct`/`class`/`enum`/`actor`/`protocol`/`typealias`/`func`) ; les fichiers *extension-only* héritent de la vivacité du type étendu ; un fichier qui **ajoute** des types + des `extension` n’est vivant que si ses **propres** types sont référencés.
- Point fixe : un lot mort peut en rendre d’autres morts (2 rounds ici).
- Conservatisme : en doute → B ou D, jamais A.
- Faux positifs connus du scan préliminaire utilisateur corrigés : `PlozzApp`/`AppIntents` → D intouchable ; `SearchView` remplacé en prod par `EnglobedSearchView` (SearchView = C-B) ; extensions sur types vivants ne « sauvent » plus un fichier aux types morts.

## 0.1 Racines d’atteignabilité

| Racine | Rôle |
| --- | --- |
| `Englobed` (`project.yml`) | App tvOS ; deps produits `AppShell`, `FeatureLiveTV`, `FeaturePlayback`, `EnginePlozzigen` ; embed `EnglobedTopShelf` |
| `App/Plozz/PlozzApp.swift` | `@main` |
| `App/Shared/*` | AppIntents / Siri (intouchable) |
| `EnglobedTopShelf` | Appex ; sources `TopShelf/` + 3 fichiers `TopShelfKit` par path |
| `PlozzFocusHost` / `PlozzFocusTests` / `PlozzHomeRemoteTests` | Hôtes et tests focus/remote |
| Package products | 34 libraries ; graphe entièrement atteignable depuis les racines **sauf usage réel** de `NavigationUpdateLink` |

Modules Sources atteignables (34/34 via arêtes Package.swift). **Aucun module Sources inatteignable** au sens SPM ; le seul module **fonctionnellement mort** est `NavigationUpdateLink`.

## 0.2 Graphe de modules

- Produits `.library`: 34.
- **NavigationUpdateLink** : produit + target + dépendance CoreUI ; **0** `import NavigationUpdateLink` ; **0** appel `PlozzObserveNavigationUpdates` hors `.h`/`.m`. → **classe A, phase P3**.
- Dépendances déclarées sans `import` correspondant (à traiter en P3, pas forcément à retirer) :
  - `AppRuntime` → `FeatureStremio`
  - `AppRuntime` → `RatingsService`
  - `CoreUI` → `NavigationUpdateLink`
  - `FeatureAuth` → `FeatureStremio`
  - `FeatureAuth` → `ProviderStremio`
  - `FeatureAuthCore` → `ProviderStremio`
  - `FeatureTwitch` → `FeaturePlayback`
  - `ProviderStremio` → `CoreSecureStore`
- `AetherEngineFeatures` : consommé comme edge SPM ; le code importe `AetherEngine` via `@_exported` (pattern volontaire).
- `Packages/EnglobeDCore` : package de confort pour `swift test` ; sources symlinkées ; **pas** une dep path du Package racine.

## 0.3 Atteignabilité fichiers / symboles

- Fichiers prod scannés: **1560**.
- Orphelins (point fixe): **79** fichiers / **7054** lignes — A=10, B=64, D=5.
- Fichiers prod référencés **seulement par des tests**: **34** (classe C).

### Classe A — orphelins hors périmètre (P4)

| Chemin | Lignes | Preuve | Risque | Phase |
| --- | ---: | --- | --- | --- |
| `Sources/CoreModels/SeriesScheduleSeerReflection.swift` | 47 | `rg -n '\\b(SeriesScheduleSeerReflection)\\b' Sources App TopShelf Tests Package.…` → vide hors self/cluster | low | P4 |
| `Sources/CoreModels/TrackerHistoryExportSession.swift` | 347 | `rg -n '\\b(TrackerHistoryExportError|TrackerHistoryExportState|TrackerHistoryExp…` → vide hors self/cluster | low | P4 |
| `Sources/CoreNetworking/AnimeIDMapper.swift` | 186 | `rg -n '\\b(AnimeMappedIDs|AnimeIDMapper)\\b' Sources App TopShelf Tests Package.…` → vide hors self/cluster | low | P4 |
| `Sources/CoreUI/TrackerConnectedStatus.swift` | 26 | `rg -n '\\b(TrackerConnectedStatus)\\b' Sources App TopShelf Tests Package.swift …` → vide hors self/cluster | low | P4 |
| `Sources/FeatureSettings/TrackerActivationRow.swift` | 38 | `rg -n '\\b(TrackerActivationRow)\\b' Sources App TopShelf Tests Package.swift pr…` → vide hors self/cluster | low | P4 |
| `Sources/FeatureSettings/TrackerHistoryImportView.swift` | 312 | `rg -n '\\b(TrackerHistoryImportView|TrackerHistoryComparisonContent|TrackerHisto…` → vide hors self/cluster | low | P4 |
| `Sources/FeatureSettings/TrackerHistoryReviewResults.swift` | 188 | `rg -n '\\b(TrackerHistoryResultFilter|TrackerHistorySettingsStack|TrackerHistory…` → vide hors self/cluster | low | P4 |
| `Sources/MetadataKit/LRCLIBLyricsProvider.swift` | 348 | `rg -n '\\b(LRCLIBLyricsProvider|LRCLIBRecord)\\b' Sources App TopShelf Tests Pac…` → vide hors self/cluster | low | P4 |
| `Sources/NavigationUpdateLink/` | 26 | `rg -n 'import NavigationUpdateLink|PlozzObserveNavigationUpdates' --glob '*.swif…` → vide hors self/cluster | low | P3 |

**Module A:** `Sources/NavigationUpdateLink/` (P3) — preuves ci-dessus.

### Classe B — orphelins dans le périmètre (NE PAS SUPPRIMER)

Exemples demandés / confirmés non référencés en production :

| Symbole / fichier | Lignes | Constat |
| --- | ---: | --- |
| `LiveTVChannelPreferencesView` | 183 | 0 ref prod ; orphelin B |
| `DiscoverBrowseView` | 207 | refs tests seulement → C-B |
| `HeroDiscoveryPlaybackTarget` | 220 | refs tests seulement → C-B |
| `StremioAccountController` | 145 | refs tests seulement → C-B |
| `StremioStreamSelectionSupport` | 87 | refs tests seulement → C-B |
| `PlozzPlaceholderRail` | 90 | orphelin B |
| `SearchView` | 331 | prod utilise `EnglobedSearchView` ; SearchView = C-B |
| `ServerPickerView` | 344 | orphelin B (README only) |
| `HeroPagingDotsView` | 353 | orphelin B |
| `SetupSummaryView` | 176 | C-B (FocusHost fixtures) |
| `BrandQRCodeView` / `PlexLogoMark` | 75 | C-B (QR tests) ; nom Plex dans type — D/B |
| `HouseholdDevicesStore` | 85 | orphelin B (KVS prefix `com.plozz.syncSetup.device.`) |
| `SyncedTokenBox` | 217 | orphelin B (infra Keychain) |

Liste complète des 64 orphelins B : voir `manifest.json` → `candidates` where `class=B` & `kind=orphan_file`.

### Classe C — référencés seulement par tests

| Fichier | Lignes | Sous-classe | Action |
| --- | ---: | --- | --- |
| `Sources/FeatureSearch/SearchView.swift` | 331 | C-B | in-scope test-only — NE PAS supprimer (à brancher) |
| `Sources/FeatureHome/HomeHeroView+Artwork.swift` | 288 | C-B | in-scope test-only — NE PAS supprimer (à brancher) |
| `Sources/CoreUI/DiagnosticRecordingStatus.swift` | 237 | C-B | in-scope test-only — NE PAS supprimer (à brancher) |
| `Sources/CoreNetworking/ServerAddressResolver.swift` | 224 | C-D | test-only ambiguous |
| `Sources/AppRuntime/HeroDiscoveryPlaybackTarget.swift` | 220 | C-B | in-scope test-only — NE PAS supprimer (à brancher) |
| `Sources/AppRuntime/ApplicationSceneLifecycle.swift` | 215 | C-D | test-only ambiguous |
| `Sources/FeatureHomeCore/DiscoverBrowseView.swift` | 207 | C-B | in-scope test-only — NE PAS supprimer (à brancher) |
| `Sources/CoreUI/HeroStageMetrics.swift` | 201 | C-B | in-scope test-only — NE PAS supprimer (à brancher) |
| `Sources/CoreUI/SetupSummaryView.swift` | 176 | C-B | in-scope test-only — NE PAS supprimer (à brancher) |
| `Sources/CoreUI/SeasonDownloadRowLabel.swift` | 170 | C-A-eligible | OOS or dead download/tracker UI — delete with production in P4/P6 if Class A |
| `Sources/CoreUI/SeasonEpisodeActions.swift` | 165 | C-A-eligible | OOS or dead download/tracker UI — delete with production in P4/P6 if Class A |
| `Sources/CoreModels/SyncReconciler.swift` | 164 | C-A-eligible | OOS or dead download/tracker UI — delete with production in P4/P6 if Class A |
| `Sources/CoreModels/EpisodeReleaseDisplay.swift` | 148 | C-D | test-only ambiguous |
| `Sources/CoreUI/SeasonEpisodeRowContent.swift` | 147 | C-D | test-only ambiguous |
| `Sources/FeatureStremioCore/StremioAccountController.swift` | 145 | C-B | in-scope test-only — NE PAS supprimer (à brancher) |
| `Sources/CoreModels/HeroArtworkPlan.swift` | 141 | C-B | in-scope test-only — NE PAS supprimer (à brancher) |
| `Sources/FeaturePlayback/LiveTVMobileNetworkController.swift` | 120 | C-B | in-scope test-only — NE PAS supprimer (à brancher) |
| `Sources/CoreSecureStore/SerializedCredentialPublisher.swift` | 118 | C-D | test-only ambiguous |
| `Sources/CoreNetworking/LocalSubnetScanner.swift` | 117 | C-D | test-only ambiguous |
| `Sources/EnginePlozzigen/PlozzigenAuthenticatedHTTPStreamProber.swift` | 92 | C-B | in-scope test-only — NE PAS supprimer (à brancher) |
| `Sources/CoreModels/MediaLibraryFlavor.swift` | 88 | C-D | test-only ambiguous |
| `Sources/CoreModels/HomeScheduleRowBuilder.swift` | 87 | C-B | in-scope test-only — NE PAS supprimer (à brancher) |
| `Sources/FeatureStremioCore/StremioStreamSelectionSupport.swift` | 87 | C-B | in-scope test-only — NE PAS supprimer (à brancher) |
| `Sources/FeatureLiveTVCore/LiveTVPrototypeCatalog.swift` | 82 | C-B | in-scope test-only — NE PAS supprimer (à brancher) |
| `Sources/FeatureProfiles/ProfileSummaryGrid.swift` | 80 | C-B | in-scope test-only — NE PAS supprimer (à brancher) |
| `Sources/FeatureAuth/BrandQRCodeView.swift` | 75 | C-B | in-scope test-only — NE PAS supprimer (à brancher) |
| `Sources/CoreUI/ServerAddressSettingsLink.swift` | 51 | C-B | in-scope test-only — NE PAS supprimer (à brancher) |
| `Sources/CoreUI/DownloadProgressButtonLabel.swift` | 48 | C-A-eligible | OOS or dead download/tracker UI — delete with production in P4/P6 if Class A |
| `Sources/CoreUI/CardFocusStyleEnvironment.swift` | 44 | C-B | in-scope test-only — NE PAS supprimer (à brancher) |
| `Sources/FeaturePlayback/LivePictureInPictureLifecycle.swift` | 40 | C-D | test-only ambiguous |
| `Sources/CoreUI/HeroActionRow.swift` | 31 | C-B | in-scope test-only — NE PAS supprimer (à brancher) |
| `Sources/FeatureTwitchCore/TwitchChatBuffer.swift` | 26 | C-B | in-scope test-only — NE PAS supprimer (à brancher) |
| `Sources/CoreModels/MediaShareWorkScope.swift` | 14 | C-A-eligible | OOS or dead download/tracker UI — delete with production in P4/P6 if Class A |
| `Sources/FeaturePlayback/MobilePlaybackDisplaySleepModifier.swift` | 9 | C-B | in-scope test-only — NE PAS supprimer (à brancher) |

`SeasonDownloadRowLabel` / `SeasonEpisodeActions` / `DownloadProgressButtonLabel` / `MediaShareWorkScope` : **C-A-eligible** (hors périmètre downloads/shares) — candidats P4+P6 **seulement** après re-preuve feuille.

`SyncReconciler` : plutôt **C-B/D** (infra sync, pas clairement OOS CLAUDE.md) malgré le tag automatique — **à décider**.

### Classe D — doute / vivant / persistance

Voir §0.4 (code vivant OOS) et intouchables App entry.

## 0.4 Inventaire hors périmètre (mots-clés)

Comptes de fichiers Swift (`Sources/`+`App/`) contenant le mot-clé :

| Famille | # fichiers | Statut dominant |
| --- | ---: | --- |
| Plex | 245 | **D vivant** (Profile/AppState/RootView) + stubs + assets |
| Jellyfin | 141 | commentaires + discovery parser + assets ; Provider retiré |
| Seerr | 70 | Profile persistant + UI stub |
| Trakt | 40 | outbox WatchMutation + SettingsSearch pages stub |
| Emby | 35 | commentaires / Bonjour / assets |
| WeTrakr | 21 | namespaces + flags |
| Silo | 20 | setup request/diagnostic résiduels |
| Simkl | 17 | outbox / search pages |
| WebDAV | 13 | NetworkFileLocator Codable |
| Last.fm | 6 | Info.plist / Settings pages |
| Subsonic | 2 | commentaires / logo |

### Hotspots vivants (ordre de gravité — P5)

| Chemin | ~Lignes | Classe | Risque persistance |
| --- | ---: | --- | --- |
| `Sources/AppShell/AppState.swift` | 2243 | D | HIGH — central |
| `Sources/CoreModels/Profile.swift` | 1005 | D | HIGH — persisted keys; need tolerant decode before removal |
| `Sources/AppShell/RootView.swift` | 2179 | D | HIGH |
| `Sources/AppShell/ProfileFlowModel.swift` | 1017 | D | HIGH |
| `Sources/CoreUI/ProfileLockCopy.swift` | 410 | D | med — strings + possibly xcstrings |
| `Sources/FeatureProfiles/ProfileEditorView.swift` | 1056 | D | med |
| `Sources/FeatureProfiles/ProfileLockSetupView.swift` | 187 | D | HIGH persisted |
| `Sources/AppRuntime/PlexHomeUsersModel.swift` | 203 | D | HIGH |
| `Sources/CoreUI/PlexHomeOnboardingView.swift` | 274 | D | med |
| `Sources/AppRuntime/UniversalWatchlistRuntime.swift` | 2234 | D | HIGH persisted outbox |
| `Sources/AppRuntime/AccountsProvidersModel.swift` | 891 | D | med |
| `Sources/CoreModels/MediaProvider.swift` | 1018 | D | low-med |
| `Sources/CoreModels/ProfileLock.swift` | 188 | D | HIGH persisted |
| `Sources/CoreModels/PlexHomeUser.swift` | 44 | D | HIGH |
| `Sources/CoreModels/WatchMutation.swift` | 692 | D | HIGH persisted |
| `Sources/CoreModels/NetworkFilePlayback/NetworkFileLocator.swift` | 801 | D | HIGH persisted |
| `Sources/FeatureSettings/SMBProfileLibrarySection.swift` | 79 | D | med |
| `Sources/CoreModels/MusicProvider.swift` | 369 | D | med |
| `Sources/CoreModels/MusicModels.swift` | 298 | D | med |
| `Sources/FeatureDiscoveryCore/JellyfinDiscoveryParser.swift` | 136 | D | med — verify call sites before A |
| `Sources/CoreNetworking/SiloSetupRequest.swift` | 92 | B | low |
| `Sources/CoreModels/SiloSetupDiagnostic.swift` | 79 | B | low |
| `Sources/FeaturePlayback/PlexBIFThumbnailLoader.swift` | 174 | D | med |
| `Sources/CoreModels/DiscPlayback.swift` | 126 | D | med |
| `Sources/FeaturePlayback/DiscMenuPlayerContent.swift` | 123 | D | med |
| `App/Resources/Info.plist` | 0 | D | HIGH build/config |

`ProviderKind` est déjà limité à `iptv`/`stremio`/`twitch` (raw values retirés **throw** au decode — risque comptes Plozz anciens).

AniList dans **MetadataKit/RatingsService** = enrichissement métadonnées **vivant** (pas le tracker OAuth retiré) — **ne pas classer A**.

## 0.5 Ressources

- `Localizable.xcstrings` : **5915** clés, **1139** `extractionState: stale` (P7 : ne retirer que si texte **et** id absents partout).
- Build n’autorise que **en/fr** (`scripts/check-localization.sh` `ALLOWED = {en, fr}`).
- `scripts/localization/` : 14 `.lproj` + `tv-strings.json` — **aucun appelant** trouvé pour `prune-localizations.py` ; `tools/l10n-*` ne pointe pas clairement ce dossier → candidat P7 **à décider** (peut être source humaine hors CI).
- Imagesets App orphelins (0 ref string) : `AniListLogo`, `MALLogo` (AniListLogo **est** référencé via RatingAssets / RatingsBadgeRow — re-vérifier alias ; MALLogo A probable).
- ProviderAssets orphelins probables : `JellyfinLogo`, `EmbyLogo`, `SiloLogo`, `NavidromeLogo`, `PlexLogo` (PlexLogoMark dans BrandQRCodeView — vérifier s’il utilise l’asset ou SF Symbol).
- `SeerrIcon` : encore cité dans `ProfileSettingsCategory` → D/P5 pas P7 aveugle.
- Fonts listées dans `project.yml` `UIAppFonts` : toutes conservées (intouchable tant que liées).
- Notices `Libass*` / `LibTrueHD*` : **intouchables** sans preuve de délien.
- `ReleaseNotes.json` : conservé (référencé project.yml).

## 0.6 Tests

- 41 répertoires sous `Tests/`.
- **CoreSecureStoreTests** : fichiers présents, **absent** de `Package.swift` et `project.yml` → suite morte (A / P6).
- `ProviderPlaybackIntegrationTests` : déclaré dans Package.swift mais n’importe aucun module app ; harness encore centré jellyfin/plex/emby/silo → P6 après P5.
- PresentationSupport / FocusHost : consommés via `project.yml` (KEEP).
- TestSupport* : consommés par testTargets Package (KEEP).

## 0.7 CI / outillage / docs

### Workflows KEEP
`ci.yml`, `ci-full.yml`, `build-ipa.yml`, `unsigned-ipa.yml`, + `codemagic.yaml`.

### Workflows classe A (P1) — ciblent encore `brandomoore/Plozz` ou TestFlight/Discord

- `.github/workflows/app-store-releases.yml` — brandomoore/Plozz App Store sync
- `.github/workflows/discord-bridge.yml` — Discord bridge; ungated check job
- `.github/workflows/issue-triage.lock.yml` — Plozz Copilot triage
- `.github/workflows/issue-triage.md` — Plozz triage source
- `.github/workflows/testflight-declarations.yml` — TestFlight; ungated
- `.github/workflows/testflight-discord.yml` — TestFlight Discord; ungated test job
- `.github/workflows/testflight-resolutions.yml` — TestFlight resolutions; ungated test
- `.github/workflows/website-roadmap-refresh.yml` — brandomoore/Plozz website roadmap

Jobs **non gated** pouvant tourner sur Helky-1/EnglobeD. : `discord-bridge`/`check`, `testflight-discord`/`test`, `testflight-resolutions`/`test`, `testflight-declarations` entier.

### tools/ — résumé

Classification auto: {'REFERENCED': 51, 'OOS_ORPHAN': 17, 'KEEP': 28, 'ORPHAN_CANDIDATE': 50, 'OOS_REFERENCED': 44, 'DOC_ONLY': 1}.

KEEP confirmés (ci): `ci-shards.py`, `run-tests.sh`, `run-bounded.py`, `ci-cache.py`, `generate-project.sh`, `arch-guard.py`, `l10n-*` (patterns ci.yml), `with-apple-build-lease.sh`, etc.

P1 tools: `discord-*.py`, `testflight-*.py`, `sync-app-store-releases.py`, `refresh-website-roadmap.py`, `format-triage-comments.py` + tests associés.

P2 OOS: `tools/disc-menu-lab/**`, `vendor-bluray.py`, `ftp-playback-*`, `*tracker*`, `upload-sentry-symbols.py`, …

### scripts/
- KEEP: `ci-preflight.sh`, `ci-select-xcode.sh`, `ci-test.sh`, `make-ipa.sh`, `check-localization.sh`, `verify-ipa.sh` (via make-ipa).
- DOC_ONLY: `verify-static.py` (docs affirment Codemagic ; **absent** de `codemagic.yaml`) → P2 wire **ou** P8 doc.
- ORPHAN: `generate-placeholder-icons.py`, `prune-localizations.py`.

## 0.8 Garde-fous cassés

### `scripts/ci-preflight.sh`
Ban Jellyfin scanné sous `TV/` (inexistant) + `Packages/` seulement — **jamais** `Sources/`/`App/`. ~140 fichiers Sources contiennent encore `Jellyfin` → le garde est un no-op. **P8** : scanner `Sources App TopShelf` + liste d’exceptions courte documentée (ne pas faire échouer sur le résidu P5 non nettoyé).

### `scripts/verify-static.py`
`REMOVED_MODULES` / `REMOVED_PROVIDER_CASES` cohérents avec le gutting — mais **non branché** CI live. P2 ou P8.

### `tools/arch-guard.py`
KEEP ; fixtures de test mentionnent encore ProviderJellyfin/Plex (fixtures only).

## Totaux

| Métrique | Valeur |
| --- | ---: |
| Candidats (toutes sortes) dans manifest.json | 287 |
| Orphelins fichiers A | 8 (après errata Environment ; 1530 lignes) |
| Orphelins fichiers B | 64 (5233 lignes) |
| Test-only C | 34 |
| À décider (B/D/C-B extrait) | 114 |
| Workflows P1 | 7 |
| xcstrings stale | 1139 / 5915 |

## À décider (extrait critique)

1. **Brancher vs supprimer plus tard** : `StremioAccountController`, `StremioStreamSelectionSupport`, `LiveTVChannelPreferencesView`, `DiscoverBrowseView`, `HeroDiscoveryPlaybackTarget`, `SearchView` vs `EnglobedSearchView`.
2. **Persistance Profile/outbox** : retirer `plex*` / `seerr*` / `*Pending` trackers exige **décodage tolérant** — signalé ici, pas en P4.
3. **`NavigationUpdateLink`** : A prouvé ; OK P3 après OK humain.
4. **`verify-static.py`** : brancher dans CI ou corriger docs.
5. **`scripts/localization/`** (15 langues) : archive utile ou mort ?
6. **`SyncReconciler` + `SyncedTokenBox` + `HouseholdDevicesStore`** : infra orpheline — B/D.
7. **`CoreSecureStoreTests`** non câblé : supprimer (P6) ou ajouter au Package.
8. **ISSUE_TEMPLATE** encore Plozz/Jellyfin/iOS — P8 rebrand.

## Ordre d’exécution proposé

1. P1 CI héritée (workflows TestFlight/App Store/Discord/triage/roadmap + tools associés)
2. P2 scripts/tools orphelins (hors KEEP ci.yml/ci-full/build-ipa/unsigned-ipa/codemagic)
3. P3 NavigationUpdateLink + deps déclarées jamais importées (après preuve)
4. P4 fichiers/types classe A (feuilles → racines), 1 module/commit
5. P5 vocabulaire OOS dans code vivant (Profile/AppState/…) avec tolérance Codable
6. P6 tests/fixtures du code retiré en P4/P5
7. P7 ressources (imagesets, xcstrings stale, localization dir, notices)
8. P8 docs + garde-fous (ci-preflight Sources/, verify-static wiring decision)


## Errata / limites du scan

- Les fichiers **EnvironmentKey** (`SeerConnectedEnvironment`, éventuellement `SeasonRequestContext`) apparaissent orphelins car la clé privée n’a pas de refs externes, alors que la propriété `EnvironmentValues` **est vivante**. Reclassés **D** (pas A).
- Propriétés / méthodes dans des `extension` sans nouveau type public restent un angle mort partiel : toujours re-prouver par `rg` avant P4.

## STOP

Phase 0 terminée. **Aucune suppression effectuée.** Attente OK mainteneur avant Phase 1.
