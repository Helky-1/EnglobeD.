# Architecture Englobed

Carte cible pendant la migration depuis Plozz. Le code existant n’est pas encore
entièrement désossé : cette page décrit les **modules à conserver / introduire**
et les flux de données prévus, pas l’état exact de chaque fichier aujourd’hui.

## Surfaces produit

| Surface | Rôle |
| --- | --- |
| **Home** | Hero, rails Continuer / catalogues Stremio, raccourcis IPTV / Twitch |
| **Live TV** | Chaînes M3U, guide XMLTV / EPG, lecture live |
| **Twitch** | Browse (catégories / lives), auth device code, chat, qualité / audio seul |
| **Lecture** | Player partagé (AetherEngine) pour flux HTTP Stremio, IPTV et HLS Twitch |
| **Réglages** | Comptes Stremio / Twitch, playlists IPTV, secrets hors dépôt |

tvOS uniquement. Pas de shells iOS/iPadOS, pas de providers Plex/Jellyfin/Emby/
Silo, partages, musique ou trackers.

## Modules conservés / cibles

### Socle (hérité, à recentrer)

- **CoreModels / CoreNetworking / CoreUI** — modèles, HTTP, composants focus.
- **AppRuntime / AppShell** — composition runtime et shell **tvOS**.
- **FeatureHome / FeatureLiveTV / FeaturePlayback / FeatureSettings /
  FeatureAuth / FeatureProfiles / FeatureSearch** — UI et orchestration
  existantes à recentrer sur Stremio / IPTV / Twitch.
- **MetadataKit / RatingsService** — métadonnées (TMDB pour Stremio) ; pas de
  trackers.
- **TopShelfKit** — Top Shelf tvOS (peut être limité sous signature entreprise).

### Providers / kits cibles

| Module | Responsabilité |
| --- | --- |
| **ProviderStremio** | Auth compte, addons, catalogues, bibliothèque, Continuer, résolution de flux HTTP, sous-titres addons |
| **StremioKit** | Client protocole Stremio (manifests, ressources) isolé du shell UI |
| **TwitchKit** | OAuth device code, GQL / usher HLS (**module isolé remplaçable**), chat IRC, qualités, audio seul |
| **Provider IPTV existant** (FeatureLiveTV / provider M3U+XMLTV) | Playlists, lineup, EPG — sans Xtream/serveurs média hors scope |

Les `Feature*Core` portent le comportement partagé ; les shells restent minces
(voir `AGENTS.md`).

## Flux de données

```text
                    ┌─────────────┐
                    │  AppShell   │  tvOS tabs / navigation
                    │  AppRuntime │
                    └──────┬──────┘
           ┌───────────────┼───────────────┐
           ▼               ▼               ▼
     FeatureHome     FeatureLiveTV    Twitch UI
           │               │               │
           ▼               ▼               ▼
   ProviderStremio    IPTV/M3U+XMLTV    TwitchKit
   + StremioKit            │               │
           │               │               │
           └───────────────┼───────────────┘
                           ▼
                   FeaturePlayback
                   (AetherEngine)
```

### Home

1. Profil actif → sources configurées (Stremio, IPTV, Twitch).
2. `FeatureHome` demande rails / hero aux providers (catalogues Stremio,
   Continuer, raccourcis chaînes / lives).
3. Artwork et métadonnées via MetadataKit / TMDB quand l’addon ne suffit pas.
4. Navigation vers détail Stremio, guide Live TV, ou live Twitch — **scoped** à
   la stack de l’onglet.

### Live TV

1. Playlist M3U → chaînes ; XMLTV → EPG.
2. Guide / favoris dans FeatureLiveTV.
3. Lecture URL HTTP(S) → FeaturePlayback.

### Twitch

1. Device-code OAuth → jeton en Keychain (jamais loggé).
2. Browse catégories / lives via TwitchKit.
3. Usher / GQL → URL HLS ; chat IRC en parallèle.
4. Qualité / audio seul → paramètres session lecture.

### Lecture (Stremio)

1. Titre → addons → liste de **flux** ; infoHash grisé / non jouable.
2. Choix utilisateur d’un flux HTTP → FeaturePlayback (+ sous-titres addon).

## Hors carte

Tout provider serveur média, share, musique, tracker, Seerr, téléchargements
offline mobile, et cibles iOS/iPadOS. Voir `CLAUDE.md` et
`.cursor/rules/englobed-scope.mdc`.
