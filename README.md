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
  (**26.0**). Toolchain CI : **Xcode 27+** (exigé par AetherEngine amont).
- Projet : `tools/generate-project.sh` (XcodeGen).
- Cohérence SwiftPM / XcodeGen : `python3 -I scripts/verify-static.py` (fail-fast CI).
- IPA non signée : `scripts/make-ipa.sh` → `build/Englobed-<version>-<build>.ipa`
  (contrôles Top Shelf + frameworks Aether/libav*).
- CI : Codemagic workflow `englobed-tvos` (`codemagic.yaml`, `xcode: latest`).
- Signature sideload : **Signulous** — guide
  [docs/build-codemagic-signulous.md](docs/build-codemagic-signulous.md).
- Secrets (groupe `englobed`, jamais commités) : `TWITCH_CLIENT_ID`,
  `TMDB_BEARER_TOKEN`. Absents → UI « non configuré », build OK.
- Localisation : **en** + **fr** uniquement (`scripts/check-localization.sh`).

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
XcodeGen + `scripts/verify-static.py` + `scripts/make-ipa.sh`; CI on Codemagic;
sideload via Signulous. See `docs/README.md`. Secrets: `TWITCH_CLIENT_ID`,
`TMDB_BEARER_TOKEN`. Locales: **en** + **fr** only. Floor: **tvOS 26.0**.
