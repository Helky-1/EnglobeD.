# Playback engines (Englobed / tvOS)

Lecture unifiée via **AetherEngine** (branding historique « Plozzigen ») et, si
besoin, chemins AVPlayer natifs. Obligations LGPL : [NOTICE.md](../NOTICE.md).

## Englobed ASS note

Englobed no longer vendors a local AetherEngine ASS frame patch (`PLOZZ_FRAME_ASS`); subtitle rendering uses the stock upstream engine path only.


## Entrées supportées (cible)

| Source | Entrée | Notes |
| --- | --- | --- |
| Stremio | Flux **HTTP(S)** | infoHash / torrent natif hors scope (grisé) |
| IPTV | URL live M3U (HLS, TS, …) | Voir historique [iptv-history.md](iptv-history.md) |
| Twitch | HLS (usher / GQL via TwitchKit) | Module isolé remplaçable |

Hors scope : transcodage serveur Plex/Jellyfin, disques Blu-ray/share, PiP iOS,
téléchargements offline mobile, musique.

## Vue d’ensemble

- **AetherEngine** — demux / decode logiciel (FFmpeg LGPL) pour formats que
  AVPlayer ne couvre pas bien ; frameworks dynamiques embarqués.
- **AVPlayer** — peut rester sur certains HLS / MP4 simples selon le routeur
  hérité ; toute évolution doit rester tvOS.

Le routeur de lecture vit dans FeaturePlayback / runtime hérité. Pendant la
migration, conserver le comportement IPTV fiable ; brancher Stremio HTTP et
Twitch HLS sur la même session player.

## IPTV live

Points durables issus du prototype :

- Distinguer playlist M3U, redirects HLS, et probes de format.
- Annuler / sérialiser les changements de chaîne ; ne pas laisser deux
  connexions se chevaucher.
- Diagnostics typés et redactés — pas de secrets dans les logs.
- Détail des incidents passés : [live-tv-prototype.md](live-tv-prototype.md),
  [live-tv-reliability.md](live-tv-reliability.md).

## Audio / sous-titres / AirPlay

- Pistes audio et sous-titres : [subtitle-audio-roadmap.md](subtitle-audio-roadmap.md).
- Récupération audio AirPlay / HomePod (héritage) :
  [airplay-audio-recovery.md](airplay-audio-recovery.md).

## Sideload

Une IPA re-signée (Signulous) peut perdre Top Shelf / CloudKit ; la lecture ne
doit pas en dépendre. Voir [unsigned-ipa-signing.md](unsigned-ipa-signing.md).

## Vérification

- Fixture HTTP / HLS locale ou enregistrée.
- `swift test --package-path …` sur les packages moteur / provider touchés.
- Sur device : un titre Stremio HTTP, une chaîne IPTV, un live Twitch.
