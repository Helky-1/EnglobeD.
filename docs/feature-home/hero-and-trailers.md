# Hero, trailers (Englobed)

## Comportement Home

- Wordmark + crossfade ; Play/Watchlist immédiatement utilisables.
- Slides déjà chargés : pas de fade/dim au change/pull.
- Réserver le slot trailer / actions async dès la 1ʳᵉ frame.
- Artwork paysage pour seed detail.

Règles partagées : [swiftui-guidelines.md](../swiftui-guidelines.md#hero-continuity).

## Trailers

Sources trailer via métadonnées / addons quand disponibles. Pas de theme music
serveur / Kids Discovery plex-like comme produit Englobed.

## Ownership

FeatureHomeCore compose le hero ; discovery ownership ne doit pas retarder le
handoff wordmark vers le détail.
