# Stremio → Englobed integration design

## Mapping Stremio → modèles Plozz

| Stremio | Plozz |
| --- | --- |
| Compte (`authKey` + user) | `UserSession` (`provider: .stremio`), `accessToken` = authKey (Keychain via `SessionStore` / CoreSecureStore). Jamais UserDefaults, jamais loggé en clair. |
| Addon + `catalog` (type/id) | `MediaLibrary` (une entrée par catalogue pertinent film/série/autre). Id stable: `transport\|type\|catalogId`. |
| `MetaPreview` / `MetaDetail` | `MediaItem` (movie/series). Ids Stremio inchangés (`tt…`, `tt…:s:e`). `providerIDs["Imdb"]` si id `tt…`. |
| `videos[]` (série) | Saisons synthétiques via `children(of:)` ; épisodes via `episodes(inSeason:ofSeries:)`. Id saison: `{seriesId}#season={n}`. |
| `Stream` (HTTP) | `MediaVersion` (une version = un flux). Libellé multi-ligne: addon + title/description ; `sizeBytes` / `fileName` depuis `behaviorHints`. |
| Flux torrent / YouTube / externe | Même liste, `selectionBlockReason` renseigné → grisés, non sélectionnables. Pas de scoring. |
| `proxyHeaders.request` | `PlaybackRequest.httpHeaders` (+ `streamURL`). |
| `stream.subtitles` + resource `subtitles` | `MediaTrack` externes (URL, langue normalisée). Pas d’OpenSubtitles. |
| Library item (`timeOffset`, `video_id`, `removed`) | Continue Watching / vu / Watchlist (`WatchlistProviding` ↔ `removed`). |

`playbackInventoryRequiresEnrichment = true` : les versions ne sont résolues qu’à l’ouverture du sélecteur / Play. `searchesOnDevice = false`. `trailers` = `[]` (pas de YouTube in-app).

## Points d’accroche

1. **Package** — dépendance path `Packages/StremioKit` ; modules `ProviderStremio` (adaptateur `MediaProvider`) et `FeatureStremio` (UI compte / addons / préférence de flux).
2. **Registry** — `ManagedProviderRegistry.register(.stremio)` + `ProviderKind.functionalCases` / `supportsAccountReauthentication`.
3. **Auth** — `FeatureStremio` / `AddAccountView` → QR device-link (`link.stremio.com`, polling) avec récupération `addonCollectionGet`, ou e-mail/mot de passe ; comptes passwordless (Facebook/Apple) orientés vers le QR ; `sessionExpired` → bandeau de reconnexion (`AppError.unauthorized`), pas de crash.
4. **Home** — catalogues = libraries → rangées via le système de sections FeatureHome existant (ordre/visibilité utilisateur). Rangée Continuer: `timeOffset > 0` et progression &lt; 95 % ; next-up si dernier épisode ≥ 90 %.
5. **Lecture** — réutilise le sélecteur de versions ; réglage « Choisir le flux » manuel (défaut, `askEveryTime`) ou auto (`serverOrder` = premier HTTP direct dans l’ordre des addons).
6. **Progression** — `reportPlayback` → `datastorePut` avec anti-rebond 30–60 s + pause/arrêt ; seuil vu 90 % ; ne jamais écraser une progression distante plus avancée sans lecture réelle.
7. **Réglages** — FeatureStremio: compte, liste d’addons (activation / ordre **locaux**, non écrits dans le compte), `configurationRequired` désactivés, Actualiser, texte d’aide.
8. **Métadonnées** — si id IMDb, enrichissement via MetadataKit/TMDB existants (pas de nouveau client).

## Écarts assumés

- API compte Stremio non documentée (miroir `stremio-core`) ; Facebook/Apple passwordless refusés avec message actionnable.
- Pas de torrent / YouTube / externe playable ; pas de proxy IPTV réutilisé (module IPTV intact).
- Préférences addons locales seulement (pas d’`addonCollectionSet`).
- Twitch reste un stub `ProviderKind` non fonctionnel.
- Signatures larges de `MediaProvider` : les méthodes non pertinentes héritent des defaults (collections, hubs, Live TV, etc.).
