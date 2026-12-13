# Englobed

Client **Apple TV (tvOS)** natif pour **Stremio**, **IPTV** et **Twitch**.

Fork de [Plozz](https://github.com/brandomoore/Plozz) (Brandon Moore),
**[GPL-3.0](LICENSE)** — voir [LICENSE-EXCEPTION.md](LICENSE-EXCEPTION.md) et
[NOTICE.md](NOTICE.md). **Aucun contenu n’est fourni** : comptes, addons et
playlists viennent de l’utilisateur.

## Fonctionnalités

| Domaine | Contenu |
| --- | --- |
| **Stremio** | Compte, addons, catalogues, Continuer, flux **HTTP**, sous-titres addons, TMDB |
| **IPTV** | Playlists **M3U** / Xtream, guide **XMLTV** |
| **Twitch** | OAuth device code, lives, chat IRC, qualité, audio seul |
| **Lecteur** | **AetherEngine 7.82.0** (amont, via `Packages/AetherEngineFeatures`, trait `DolbyVisionFelCurves`) |
| **tvOS** | 5 onglets (Accueil, Live TV, Twitch, Recherche, Réglages), **Top Shelf** |

## Hors scope

iOS / iPadOS · Plex / Jellyfin / Emby / Silo · partages réseau · musique ·
téléchargements · trackers (Trakt, Simkl, AniList, MAL, Last.fm) · Seerr ·
torrent natif · TestFlight / App Store / fastlane comme livraison.

## Build et distribution

- Version minimale tvOS : **`Config/version.xcconfig`** → `TVOS_DEPLOYMENT_TARGET`
  (**26.0**). Toolchain CI : **Xcode 27+** (exigé par AetherEngine 7.82.0).
- Projet : `tools/generate-project.sh` (XcodeGen).
- Localisation : **en** + **fr** uniquement (`scripts/check-localization.sh`).

### Scripts CI (`scripts/`)

| Script | Rôle |
| --- | --- |
| `ci-preflight.sh` | Contrôles offline : pins AetherEngine, XcodeGen, clés Info.plist, interdits **nouveaux** `Jellyfin` sous `Sources/`/`App/`/`TopShelf/` (allowlist des résidus), produits Package sans consommateur, avertissement fichiers Swift > 500 lignes |
| `ci-select-xcode.sh` | Sélection / vérification Xcode non-bêta **majeure ≥ 27** (échec explicite sinon) |
| `ci-test.sh` | `swift test` sur EnglobeDCore, StremioKit, IPTVKit, TwitchKit (SKIP si package absent) ; ne s’arrête pas au premier échec ; `build/test-summary.txt` |
| `make-ipa.sh` | Génère le projet, résout les paquets, archive l’IPA, écrit `build/version.txt` + `build/engine-versions.txt`, appelle `verify-ipa.sh` |
| `verify-ipa.sh` | Contrôle IPA (bundle id, version, MinimumOSVersion, AppleTVOS, Top Shelf, Frameworks Aether*) |

### Variables d’environnement

| Variable | Défaut / usage |
| --- | --- |
| `BUNDLE_ID` | `com.englobed.tv` |
| `HEIGHT_CHANNELS` | Indice optionnel variante Heights (informatif) |
| `TESTS_BLOCKING` | `0` sur branche → IPA même si un test échoue (avertissement) ; `1` sur tag `v*` |
| `REQUIRE_SECRETS` | `0` sur branche → secrets absents = avertissement ; `1` sur tag `v*` |
| `APP_VERSION` / marketing | Sinon `MARKETING_VERSION` dans `Config/version.xcconfig` |
| `BUILD_NUMBER` | `CFBundleVersion` (Codemagic / compteur git) |
| `RELEASE_TAG` | Tag `v*` → force le mode release des scripts de test |
| `TWITCH_CLIENT_ID`, `TMDB_BEARER_TOKEN` | Optionnels ; absents → UI « non configuré » (jamais loggés en clair, longueur seulement) |

### CI de référence et artefacts

- **Référence** : Codemagic `englobed-tvos` (`codemagic.yaml`, `xcode: 27.2`,
  `mac_mini_m2`) — préflight → tests packages → IPA.
- **GitHub Actions** : `.github/workflows/build-ipa.yml` sur image officielle
  **`xcode-27`** (ou `xcode-27-xlarge`) — seules images hébergées listées par
  [actions/runner-images](https://github.com/actions/runner-images) avec Xcode 27.
  `workflow_dispatch` + push tags `v*`.
- Sur branche : tests et secrets **non bloquants** par défaut (IPA produite avec
  avertissements). Sur tag `v*` : tests verts + secrets requis avant publication
  de la release.
- Artefacts : `build/Englobed.ipa`, `build/version.txt`,
  `build/engine-versions.txt`, `build/test-summary.txt`.
- Signature sideload : **Signulous** — guide
  [docs/build-codemagic-signulous.md](docs/build-codemagic-signulous.md).

**ATS** : `NSAllowsArbitraryLoads` est activé car les playlists IPTV et addons
Stremio sont des hôtes utilisateur souvent en HTTP. Compromis documenté ici et
dans `project.yml`.

## Documentation

Index : [docs/README.md](docs/README.md). Points d’entrée :

- Architecture — [docs/architecture.md](docs/architecture.md)
- Désossage — [docs/gutting-report.md](docs/gutting-report.md)
- Moteur — [docs/playback-engines.md](docs/playback-engines.md),
  [docs/engine-migration-7.82.md](docs/engine-migration-7.82.md),
  checklist device [docs/engine-migration-test-plan.md](docs/engine-migration-test-plan.md)
- Stremio / Twitch — [docs/stremio.md](docs/stremio.md), [docs/twitch.md](docs/twitch.md)

## Licence

[GPL-3.0](LICENSE) + [LICENSE-EXCEPTION.md](LICENSE-EXCEPTION.md).
Provenance : [NOTICE.md](NOTICE.md). Copyrights Plozz / Brandon Moore conservés.

---

## English

**Englobed** is a native **Apple TV (tvOS)** client for **Stremio**, **IPTV**,
and **Twitch** — a GPL-3.0 fork of Plozz. No media is bundled. Playback uses
upstream **AetherEngine 7.82.0** via `Packages/AetherEngineFeatures`. Build with
XcodeGen + `scripts/ci-*.sh` + `scripts/make-ipa.sh`; reference CI on Codemagic
(`xcode: 27.2`), GitHub Actions on `xcode-27`. Sideload via Signulous. See
`docs/README.md`. Secrets: `TWITCH_CLIENT_ID`, `TMDB_BEARER_TOKEN`. Locales:
**en** + **fr** only. Floor: **tvOS 26.0**.
