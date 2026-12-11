# Stremio → Englobed — note de conception (phase 3B)

Intégration tvOS uniquement : compte Stremio, addons, catalogues Home, détail,
sélecteur de flux HTTP, sous-titres addon, progression bibliothèque. Pas de
torrent natif, YouTube, trackers, ni nouveau client TMDB.

## 1. Mapping Stremio → modèles Englobed

| Stremio | Englobed | Notes |
| --- | --- | --- |
| `StremioSession` (`authKey` + user) | `UserSession` (`provider: .stremio`) ; `accessToken` = authKey | Keychain via `CoreSecureStore` / `StremioAccountStore` + `AccountStore`. Jamais UserDefaults / logs. |
| `AddonDescriptor` + `CatalogDefinition` listable | `MediaLibrary` (1 par catalogue Home) | Ordre = addons actifs du profil. Icône = logo manifest. |
| `MetaPreview` | `MediaItem` (movie / series / video) | Affichage catalogue / search / Home. |
| `MetaDetail` | `MediaItem` détail + people (cast/director) | Cache court meta entre Home → détail. |
| `Video` (série) | Saisons via `children(of:)` ; épisodes via `episodes(inSeason:ofSeries:)` | Saison 0 = « Spéciaux », en dernier. Futurs : non lus / non lisibles. |
| `Stream` / `ResolvedStream` | `MediaVersion` (+ `PlaybackRequest`) | Addon = libellé principal ; title/description secondaires. Badges taille / filename / indices texte résolution-HDR. |
| `.torrent` / `.youtube` / `.external` / `.unsupported` | `MediaVersion.selectionBlockReason` | Grisés, non focusables lecture. |
| `proxyHeaders.request` | `PlaybackRequest.httpHeaders` | Même seam que le proxy IPTV (`httpHeaders` → moteur). |
| `stream.subtitles` + resource `subtitles` | `MediaTrack` externes | Libellé « Addon — langue » ; dédup (langue, URL). |
| `LibraryItem` (state, removed, temp, mtime) | Continue Watching / vu / watchlist | `WatchlistProviding` : add → `removed=false` ; remove → `removed=true`. |

Flags provider : `kind = .stremio`, `sharesLibraryInventoryAcrossProfiles = false`,
`searchesOnDevice = false`, `playbackInventoryRequiresEnrichment = true`
(les flux ne se résolvent qu’à Play / sélecteur). `trailers` = `[]`,
`themeMusic` = `nil`, `extras` = `[]`. Personnes : défauts MediaProvider /
enrichissement TMDB existant.

## 2. Schéma d’identifiants

`MediaItem.id` est opaque et scopé par provider/compte ; `MediaItem.kind` porte
le type. Les addons Stremio adressent meta/stream avec `(type, id)` séparés
(` /meta/series/tt0944947 `), et la bibliothèque cloud utilise `_id` = id meta
nu (souvent IMDb `tt…`).

**Choix retenu (justifié)** — conserver les ids natifs Stremio plutôt que
préfixer `"{type}:{metaId}"` :

| Entité | Id Englobed | Justification |
| --- | --- | --- |
| Film / série | `meta.id` tel quel (`tt0111161`, `tt0944947`) | Round-trip library / watchlist / streams sans strip ; type déjà dans `kind` et dans les appels addon. |
| Épisode | `video.id` natif (`tt0944947:1:1`) | Format Stremio ; saison/épisode aussi dans `seasonNumber` / `episodeNumber`. |
| Saison synthétique | `{seriesId}#season={n}` | Conteneur local uniquement ; non envoyé aux addons. |
| Catalogue / library | `{transportURL}|{type}|{catalogID}` | `transportURL` = install addon unique (les `manifest.id` peuvent se dupliquer entre miroirs). Séparateur `\|` (transport HTTPS sans `\|`). Alias historique unit-separator accepté en lecture. |

Corriger le préfixe `type:` du brief : il forcerait un encode/decode à chaque
appel addon et casserait `_id` bibliothèque. Si un jour un collision-space
multi-type apparaissait, on pourrait préfixer en façade UI uniquement.

## 3. Points d’accroche

1. **Packages** — `Packages/StremioKit` (path) ; `ProviderStremio` (adaptateur
   `MediaProvider`) ; `FeatureStremio` (UI) ; `FeatureStremioCore` (état testable
   sans SwiftUI : session, préférences flux, mapping sélecteur).
2. **Registre** — `ManagedProviderRegistry.register(.stremio)` ;
   `ProviderKind.functionalCases` / `displayName` « Stremio ».
3. **Auth / session** — `StremioAccountStore` (Keychain, par profil Plozz) +
   flux QR / e-mail FeatureStremio ; `sessionExpired` → bandeau non bloquant ;
   lecture des titres déjà chargés continue.
4. **Home** — catalogues = libraries → sections FeatureHome existantes
   (visibilité / ordre utilisateur). Préréglage : Continuer + catalogues des
   3 premiers addons actifs. Hero = premier catalogue « populaire » /
   premier catalogue film disponible ; artwork non bloquant.
5. **Search** — `AddonAggregator.search` ; résultat partiel si addon en panne ;
   debounce côté vue.
6. **Lecture** — sélecteur de versions FeaturePlayback ; réglage profil
   manuel (`askEveryTime`, défaut) / auto (`serverOrder` = premier
   `.directHTTP` ordre addons). Échec moteur → retour sélecteur + 1 essai auto
   max en mode auto.
7. **Progression** — `reportPlayback` → `datastorePut` ; anti-rebond 45 s +
   pause / stop / background ; actor séquentiel ; non-régression mtime/offset ;
   seuil vu 90 %.
8. **Réglages** — Compte, Addons (activation / ordre **locaux**), Choix du flux.
9. **Métadonnées** — si id IMDb, enrichissement MetadataKit/TMDB existant
   (après premier rendu).

## 4. Écarts assumés vs `MediaProvider`

Méthodes non impliquées pour Stremio → **implémentations par défaut** du
protocole :

- Collections / playlists / hubs / letter index / Live TV / music / downloads /
  personal collections / letterPosition.
- `person` / `items(withPerson…)` : défaut ou TMDB déjà branché ailleurs.
- `latest` : projection bornée sur les premiers catalogues (pas un inventaire
  serveur unique).
- `imageURL` : poster/background/logo/thumbnail depuis meta en cache ;
  `ownsPersistedImageURL` = URLs http(s) Stremio connues uniquement.
- `externalMediaLink` : non supporté (défaut / notFound).
- Préférences addons **locales** seulement (`addonCollectionSet` hors scope).
- Twitch reste un `ProviderKind` non fonctionnel (phase 4).

## Risques connus

API compte non documentée ; comptes Facebook/Apple passwordless ; catalogues
très larges (pagination `skip`) ; focus tvOS à valider sur Apple TV ; pas de
build tvOS dans cet environnement agent.
