# Architecture Englobed

État **cible atteinte** après les phases 1–5 et la migration moteur 7.82.0.
tvOS uniquement. Sideload (Codemagic IPA non signée → Signulous).

## Surfaces produit

| Surface | Rôle |
| --- | --- |
| **Home** | Hero, rails Continuer / catalogues Stremio, raccourcis IPTV / Twitch |
| **Live TV** | Chaînes M3U, guide XMLTV / EPG, lecture live |
| **Twitch** | Browse (catégories / lives), auth device code, chat, qualité / audio seul |
| **Recherche** | Recherche globale Stremio / Live TV / Twitch |
| **Lecture** | Player partagé (**AetherEngine 7.82.0** via `AetherEngineFeatures`) |
| **Réglages** | Comptes Stremio / Twitch, playlists IPTV, lecture, sous-titres, profils, à-propos |

Onglets Englobed : Accueil, Live TV, Twitch, Recherche, Réglages
(`NavigationDestinationDefaults.englobedTabBar()`).

## Modules

### Socle

- **CoreModels / CoreNetworking / CoreUI / CoreSecureStore / HeroUI**
- **AppRuntime / AppShell** — composition runtime et shell tvOS
- **FeatureHome(+Core) / FeatureLiveTV(+Core) / FeaturePlayback /
  FeatureSettings / FeatureAuth(+Core) / FeatureProfiles /
  FeatureSearch(+Core) / FeatureWatchlistCore**
- **MetadataKit / RatingsService / OpenSubtitlesService**
- **TopShelfKit**

### Providers / kits

| Module | Responsabilité |
| --- | --- |
| **ProviderIPTV** | Playlists M3U, Xtream léger, lineup, EPG XMLTV |
| **ProviderStremio** + **StremioKit** | Compte, addons, catalogues, Continuer, flux HTTP (infoHash grisé) |
| **FeatureTwitch(+Core)** + **TwitchKit** | OAuth device code, GQL/usher HLS isolé, chat IRC, qualité, audio seul |
| **EnginePlozzigen** + **AetherEngineFeatures** | Intégration lecteur ; wrapper pin amont **7.82.0** + trait `DolbyVisionFelCurves` |

Les `Feature*Core` portent le comportement partagé ; les shells restent minces
(voir `AGENTS.md`). Détail du désossage : [gutting-report.md](gutting-report.md).

## Flux de données

```text
                    ┌─────────────┐
                    │  AppShell   │  tvOS tabs / navigation
                    │  AppRuntime │
                    └──────┬──────┘
     ┌──────────┬──────────┼──────────┬──────────┐
     ▼          ▼          ▼          ▼          ▼
 FeatureHome FeatureLiveTV FeatureTwitch FeatureSearch FeatureSettings
     │          │          │          │
     ▼          ▼          ▼          ▼
 ProviderStremio ProviderIPTV TwitchKit  (agrégation)
 + StremioKit       │          │
     │              │          │
     └──────────────┼──────────┘
                    ▼
            FeaturePlayback
            EnginePlozzigen
            AetherEngineFeatures → AetherEngine 7.82.0
```

### Home

1. Profil actif → sources configurées (Stremio, IPTV, Twitch).
2. `FeatureHome` demande rails / hero aux providers.
3. Artwork / métadonnées via MetadataKit / TMDB quand l’addon ne suffit pas.
4. Navigation scoped à la stack de l’onglet (hero continuity :
   [swiftui-guidelines.md](swiftui-guidelines.md)).

### Live TV

1. Playlist M3U → chaînes ; XMLTV → EPG.
2. Guide / favoris dans FeatureLiveTV.
3. Lecture URL HTTP(S) → FeaturePlayback.

### Twitch

1. Device-code OAuth → jeton Keychain (jamais loggé).
2. Browse via TwitchKit ; Usher/GQL → HLS ; chat IRC.
3. Qualité / audio seul → session lecture.

### Lecture (Stremio)

1. Titre → addons → flux HTTP ; infoHash grisé / non jouable.
2. Flux choisi → FeaturePlayback (+ sous-titres addon).

### Moteur

- Consommation **uniquement** via `Packages/AetherEngineFeatures`
  (`@_exported import AetherEngine`).
- Pas de fork `brandomoore/AetherEngine` ; FFmpegBuild **4.1.0** (n9.1),
  LibDovi **2.2.0**.
- Inventaire API / écarts : [engine-migration-7.82.md](engine-migration-7.82.md).
- Checklist device : [engine-migration-test-plan.md](engine-migration-test-plan.md).

## Build / CI

1. `python3 -I scripts/verify-static.py` (fail-fast)
2. `tools/generate-project.sh` → XcodeGen
3. `scripts/make-ipa.sh` (archive unsigned + contrôles Top Shelf / Frameworks Aether*)
4. Signulous — [build-codemagic-signulous.md](build-codemagic-signulous.md)

Plancher OS : **tvOS 26.0** (`Config/version.xcconfig`). Toolchain CI : Xcode 27+
(requis par AetherEngine amont).

## Hors carte

Providers serveur média, shares, musique, trackers, Seerr, téléchargements
offline, torrent natif, cibles iOS/iPadOS, TestFlight/App Store/fastlane comme
livraison. Voir `CLAUDE.md` et `.cursor/rules/englobed-scope.mdc`.

Le désossage initial et le stack de cleanup cursor (P0–P8) sont détaillés dans
[gutting-report.md](gutting-report.md). Le préflight CI refuse les **nouveaux**
référents `Jellyfin` sous `Sources/` / `App/` / `TopShelf/` tout en listant les
résidus encore présents (`scripts/ci-preflight-jellyfin-allowlist.txt`).
