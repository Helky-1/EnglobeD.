# Testing policy (Englobed)

Choisir le **plus petit** jeu de tests qui couvre le risque. Ne pas présenter un
run partiel, un skip ou une absence de build tvOS comme une validation complète.

## Principes

- Preuves avant confiance ; annulation ≠ succès.
- Cible **tvOS** et sources Englobed : Stremio (HTTP), IPTV (M3U/XMLTV), Twitch.
- Pas de matrices Plex/Jellyfin/Emby/Silo, shares, musique, trackers, Seerr,
  ou présentation iOS/iPadOS.
- Fixtures déterministes ; secrets hors logs et hors dépôts.

## Commandes préférées

Module packages (disponible hors simulateur Apple TV) :

```bash
swift test --package-path <chemin-du-package>
```

Helpers historiques encore dans l’arbre (quand un runner macOS/tvOS est là) :

```bash
tools/run-tests.sh <TestTarget>…
tools/test-fast.sh          # sélection impact, si maintenue
tools/run-focus-tests.sh …  # focus / hosted tvOS
```

`project.yml` / `Package.swift` font autorité ; générer avec
`tools/generate-project.sh`.

## Que couvrir

| Changement | Couverture minimale |
| --- | --- |
| Modèle / kit (StremioKit, TwitchKit, IPTV) | Tests unitaires du package |
| Coordinateur / refresh / watch-state | Harness déterministe + fake clock |
| Hero / focus / navigation | Hosted/focus tests tvOS + recette manuelle |
| Lecture | Fixture HTTP/HLS ; pas de torrent natif |
| Docs seules | Aucun build app requis |

Hero, first paint, et navigation cross-tab exigent une surface réelle
(fixture hosted), pas seulement un scan de source.

## CI

Les workflows hérités Plozz peuvent encore exécuter d’anciennes suites
(fastlane, multi-providers). Pendant la migration Englobed, traiter les échecs
hors périmètre comme dette de désossage, pas comme signal produit — et ne pas
élargir le produit pour les faire passer.

## Rapport

Toujours indiquer : commandes exactes, pass/fail/skip, ce qui n’a pas été
vérifié faute de build tvOS, risques restants.
