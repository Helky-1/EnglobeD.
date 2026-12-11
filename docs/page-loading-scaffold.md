# Page loading scaffold (Englobed)

Recette pour toute surface qui charge du contenu après son header (détail,
rail, browse). Primitives partagées — ne pas inventer un chemin
fetch/placeholder parallèle.

## 1. Ordre de charge

**Sujet → enfants → contenu de l’enfant d’ouverture.** Précharger le 3ᵉ stade
dès l’arrivée des enfants ; ne pas attendre un passage de vue. Annuler les
`Task` page-local à la disparition (sinon hitching sur l’écran suivant).

## 2. Fan-out

Si plusieurs comptes / sources : passer par `CoreModels/Fanout` (merge ordre
source, `isComplete` explicite). Englobed : Stremio / IPTV / Twitch — pas de
matrices multi-serveurs média.

## 3. Réserver la géométrie, puis révéler

`PlozzReservedPlaceholder` / `PlozzPlaceholderRail` :

- `isPending` → layout réservé (pas de saut).
- `revealsPlaceholder` → peinture (skeleton).
- **Jamais** de délai mur pour armer un skeleton.

### Hero stages

- Home : Play/Watchlist utilisables tout de suite ; slides déjà chargés opaques.
- Detail : seed **landscape** seulement ; fades first-load pour art manquante.
- Réserver les slots d’actions async dès la première frame.

Voir [swiftui-guidelines.md](swiftui-guidelines.md#hero-continuity).

## 4. Texte provider

Assainir / trim les chaînes provider avant affichage ; pas de HTML brut non
prévu.

## 5. Observation budget

Limiter ce que la vue observe ; la logique lourde vit dans `Feature*Core`.

## 6. Mesurer

Ne pas inférer la perf ; [performance-debugging.md](performance-debugging.md).

## Checklist

- [ ] Ordre de charge unique documenté
- [ ] Tasks annulées à disappear
- [ ] Géométrie réservée (state, pas timer)
- [ ] Hero / navigation invariants respectés
- [ ] Tests ou recette tvOS notés
