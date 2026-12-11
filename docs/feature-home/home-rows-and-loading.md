# Home rows and loading (Englobed)

## Rails

Home présente des **rows** (Continuer, catalogues Stremio, raccourcis IPTV /
Twitch). Hero / Showcase appartiennent au layout page, pas aux rows déplaçables.

Hors scope : Upcoming/Coming Soon basés Seerr/trackers, « Recently Added »
serveur multi-library, géométrie « Mobile Home ».

## Loading

- Snapshot d’abord ; skeleton seulement sans snapshot.
- `PlozzReservedPlaceholder` / rails — state, pas timers.
- Fan-out multi-compte via `Fanout` si encore présent.
- Scaffold : [page-loading-scaffold.md](../page-loading-scaffold.md).

## Customization

Presets de rows profil-scopés ; pas de « Match server » / combined cross-library
Plex-Jellyfin.
