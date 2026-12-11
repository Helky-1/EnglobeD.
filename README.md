# Englobed

Client Apple TV natif pour **Stremio**, **IPTV** et **Twitch**.

Englobed est un fork de [Plozz](https://github.com/brandomoore/Plozz) de
Brandon Moore, publié sous **[GPL-3.0](LICENSE)** (voir aussi
[LICENSE-EXCEPTION.md](LICENSE-EXCEPTION.md) et [NOTICE.md](NOTICE.md)).
**Aucun contenu n’est fourni** : l’utilisateur apporte ses propres comptes,
addons et playlists.

## Fonctionnalités prévues

| Domaine | Contenu |
| --- | --- |
| **Stremio** | Compte, addons, catalogues, bibliothèque, Continuer, choix du flux, sous-titres via addons, métadonnées TMDB |
| **IPTV** | Playlists **M3U**, guide **XMLTV** / EPG |
| **Twitch** | Login OAuth device code, lives, chat IRC, choix de qualité, mode audio seul |
| **Lecteur** | Lecture via **AetherEngine** |
| **tvOS** | **Top Shelf** sur l’écran d’accueil Apple TV |

## Hors scope

- iOS / iPadOS
- Serveurs Plex, Jellyfin, Emby, Silo
- Partages réseau (SMB, WebDAV, NFS, SFTP, FTP, …)
- Bibliothèques musique
- Trackers (Trakt, Simkl, AniList, MAL, Last.fm, …)
- Seerr
- Torrent natif (les flux infoHash restent hors lecture)

## Build et distribution

- Génération de projet via **XcodeGen** (`tools/generate-project.sh` /
  `project.yml`).
- IPA **non signée** via `scripts/make-ipa.sh`.
- CI **Codemagic** ; signature sideload avec **Signulous**.
- Secrets d’environnement (jamais commités) :
  - `TWITCH_CLIENT_ID`
  - `TMDB_BEARER_TOKEN`

## Statut

**En cours de migration depuis Plozz.**

- [ ] CI (Codemagic, IPA non signée)
- [ ] Désossage (retrait iOS/iPadOS et sources hors scope)
- [ ] Stremio (compte, addons, catalogues, lecture HTTP)
- [ ] Twitch (OAuth device code, HLS, chat, qualité)
- [ ] Finitions (IPTV/EPG, Top Shelf, polish tvOS)

## Licence

[GPL-3.0](LICENSE) avec [LICENSE-EXCEPTION.md](LICENSE-EXCEPTION.md).
Provenance et logiciels inclus : [NOTICE.md](NOTICE.md).
Copyrights Plozz / Brandon Moore conservés.

---

## English

**Englobed** is a native **Apple TV (tvOS)** client for **Stremio**, **IPTV**,
and **Twitch**. It is a fork of [Plozz](https://github.com/brandomoore/Plozz)
by Brandon Moore (**GPL-3.0**). **No media is bundled** — you bring your own
accounts, addons, and playlists.

Planned surface: Stremio (account, addons, catalogs, library, Continue, stream
picker, addon subtitles, TMDB), IPTV (M3U + XMLTV/EPG), Twitch (device-code
login, lives, chat, quality, audio-only), **AetherEngine** playback, and
**Top Shelf**. Out of scope: iOS/iPadOS, Plex/Jellyfin/Emby/Silo, network
shares, music, trackers, Seerr, and native torrent playback.

Build with XcodeGen and `scripts/make-ipa.sh` (unsigned IPA); CI on Codemagic;
sideload signing via Signulous. Set `TWITCH_CLIENT_ID` and `TMDB_BEARER_TOKEN`
as secrets — never commit them. Status: **migrating from Plozz** (CI, strip,
Stremio, Twitch, polish — all still open).
