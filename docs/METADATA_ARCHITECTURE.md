# Metadata & artwork (Englobed)

Englobed enrichit titres **Stremio** (et rails Home) via métadonnées / artwork,
principalement **TMDB** (`TMDB_BEARER_TOKEN` — jamais commité). Pas de trackers
(Trakt, Simkl, AniList, MAL, Last.fm) ni de matrice serveurs Plex/Jellyfin.

## Principes

- L’addon Stremio reste la source primaire meta/poster quand il en fournit.
- TMDB complète id externes, artwork paysage pour heroes, textes manquants.
- Aucun BYOK utilisateur obligatoire dans l’UI tvOS de base : le token est un
  secret de build / CI (groupe Codemagic `englobed`).
- IPTV utilise logos de playlist / XMLTV ; Twitch utilise l’artwork API Twitch.

## Architecture code (cible)

- `MetadataKit` / services hérités recentrés sur TMDB + cache local profil.
- Pas de nouvelle infra proxy sauf besoin mesuré.
- Attributions et licences : rester aligné avec [NOTICE.md](../NOTICE.md).

## Hors scope

OMDb/trackers comme produit, metadata pour shares/dossiers locaux, flux iOS
de sync artwork multi-device via CloudKit (peut être absent en sideload).
