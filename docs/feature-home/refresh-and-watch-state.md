# Refresh and watch state (Englobed)

## Foreground / return

`ContentRefreshCoordinator` — seul chemin de refresh cross-écrans. Voir
[state-management.md](../state-management.md).

- Home : revalidation silencieuse ; snapshot peint avant le réseau.
- Détail film/épisode : **watch-state only** au retour.
- Série : re-fetch item/saisons/resume ; préserver saison explicite.
- Pas de second mécanisme ad-hoc dans les `body`.

## Continue Watching

Actions profil-scopées (vu / enlever). Sources Englobed : progression Stremio /
locale ; pas de sync multi-serveurs Plex/Jellyfin.

## Detail watch-state

Mise à jour played/progress uniquement — pas de reload enfants, pas de
navigation.
