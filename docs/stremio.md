# Stremio — spécification (phase 3)

Phase projet : **Stremio** (après CI et désossage). Document de périmètre,
sans code.

## Objectif

Sur Apple TV, connecter un **compte Stremio**, installer / lister des **addons**
utilisateur, parcourir **catalogues** et **bibliothèque**, reprendre
(**Continuer**), choisir un **flux HTTP**, et lire avec sous-titres issus
d’addons. Métadonnées / artwork enrichis via **TMDB** quand utile.

## Inclus

- Compte Stremio (auth, sync addons / bibliothèque côté API Stremio).
- Addons (manifests, catalogues, meta, streams, sous-titres).
- Bibliothèque et Continuer exposés sur Home / détail.
- Sélecteur de flux : uniquement les entrées **HTTP(S)** jouables.
- Sous-titres fournis par addons.
- TMDB pour compléter titres / artwork (secret `TMDB_BEARER_TOKEN`).

## Exclus

- Lecture **torrent native** / infoHash (entrées **grisées**, non sélectionnables
  pour la lecture).
- Fourniture d’addons ou de contenu par Englobed.
- Trackers tiers, serveurs Plex/Jellyfin, iOS/iPadOS.

## Parcours utilisateur (cible)

1. Réglages → connexion compte Stremio.
2. Gestion des addons (URL de manifest).
3. Home / Search → catalogues addon.
4. Détail titre → liste de flux → choix HTTP → lecteur.
5. Continuer et bibliothèque reflètent l’état compte / local profil.

## Modules

- `StremioKit` — protocole / client.
- `ProviderStremio` — pont `MediaProvider` / Feature* .
- `FeaturePlayback` — lecture AetherEngine des URLs HTTP.

Voir [architecture.md](architecture.md).

## Critères de fin de phase

- Compte + au moins un addon catalogue + un flux HTTP jouable sur tvOS.
- infoHash visible mais non jouable.
- Pas de régression IPTV / shell hors scope Stremio.
- Secrets hors logs ; tests module (`swift test --package-path …`) pour le kit /
  provider quand ils existent.
