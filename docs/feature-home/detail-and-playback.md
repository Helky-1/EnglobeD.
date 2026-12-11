# Detail and playback selection (Englobed)

## Ownership

Le détail choisit la cible Play (flux Stremio HTTP, chaîne IPTV, live Twitch).
Pas de sélecteur d’éditions multi-fichiers serveur Plex/Jellyfin.

## Navigation

Stack d’onglet isolée ; retour préserve scroll. Pipeline d’ouverture :
sujet → enfants → contenu ouvrant
([state-management.md](../state-management.md)).

## Playback prep

- Stremio : liste de flux → HTTP only ; infoHash grisé.
- IPTV / Twitch : URL live → FeaturePlayback.
- Sous-titres : [subtitle-audio-roadmap.md](../subtitle-audio-roadmap.md).

## Failures

Inventaire / prep en échec : erreur visible ; annulation ≠ succès.
