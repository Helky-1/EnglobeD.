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
| **Lecteur** | **AetherEngine** |
| **tvOS** | 5 onglets (Accueil, Live TV, Twitch, Recherche, Réglages), **Top Shelf** |

## Hors scope

iOS / iPadOS · Plex / Jellyfin / Emby / Silo · partages réseau · musique ·
téléchargements · trackers (Trakt, Simkl, AniList, MAL, Last.fm) · Seerr ·
torrent natif · TestFlight / App Store / fastlane comme livraison.

## Build et distribution

- Version minimale tvOS : **`Config/version.xcconfig`** → `TVOS_DEPLOYMENT_TARGET`
  (phase 5 : **26.0**).
- Projet : `tools/generate-project.sh` (XcodeGen).
- IPA non signée : `scripts/make-ipa.sh` → `build/Englobed-<version>-<build>.ipa`.
- CI : Codemagic workflow `englobed-tvos` (`codemagic.yaml`, `xcode: latest`).
- Signature sideload : **Signulous** — guide
  [docs/build-codemagic-signulous.md](docs/build-codemagic-signulous.md).
- Secrets (groupe `englobed`, jamais commités) : `TWITCH_CLIENT_ID`,
  `TMDB_BEARER_TOKEN`. Absents → UI « non configuré », build OK.
- Localisation : **en** + **fr** uniquement (`scripts/check-localization.sh`).

**ATS** : `NSAllowsArbitraryLoads` est activé car les playlists IPTV et addons
Stremio sont des hôtes utilisateur souvent en HTTP. Compromis documenté ici et
dans `project.yml`.

## Licence

[GPL-3.0](LICENSE) + [LICENSE-EXCEPTION.md](LICENSE-EXCEPTION.md).
Provenance : [NOTICE.md](NOTICE.md). Copyrights Plozz / Brandon Moore conservés.

---

## English

**Englobed** is a native **Apple TV (tvOS)** client for **Stremio**, **IPTV**,
and **Twitch** — a GPL-3.0 fork of Plozz. No media is bundled. Build with
XcodeGen + `scripts/make-ipa.sh`; CI on Codemagic; sideload via Signulous. See
`docs/build-codemagic-signulous.md`. Secrets: `TWITCH_CLIENT_ID`,
`TMDB_BEARER_TOKEN`. Locales: **en** + **fr** only.
