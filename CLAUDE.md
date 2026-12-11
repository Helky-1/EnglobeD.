# Englobed — agent brief

Fork de Plozz (GPL-3.0) → **Englobed** : app **tvOS uniquement** (Apple TV) =
Stremio + IPTV + Twitch. Distribution sideload (IPA Codemagic + Signulous).
Tu ne touches aux guidance / code que dans le périmètre du prompt courant.

## Périmètre

- **tvOS seulement** — pas d’UI ni de gates iOS/iPadOS.
- **Stremio** : compte + addons ; lecture des flux **HTTP seulement** ;
  infoHash / torrent natif **grisé / hors scope**.
- **IPTV** : playlists **M3U** + guide **XMLTV**.
- **Twitch** : OAuth **device code** ; lecture HLS via GQL/usher dans un
  **module isolé remplaçable** ; chat IRC ; sélection de qualité ; mode
  audio seul.

Architecture : comportement partagé dans `Feature*Core` / core / runtime ;
shells d’app minces. Continuité hero / navigation, focus tvOS, accessibilité
et reduced-effects : voir `AGENTS.md` et `docs/swiftui-guidelines.md`.

## Interdits

- iOS / iPadOS, serveurs Plex / Jellyfin / Emby / Silo, partages réseau,
  bibliothèques musique, téléchargements, trackers (Trakt, Simkl, AniList,
  MAL, Last.fm), Seerr, torrent natif.
- Nouvelles dépendances SwiftPM / bins sans demande explicite.
- Secrets dans logs, commits, fixtures, screenshots (Keychain + logs sûrs).
- Modifier `LICENSE`, `NOTICE.md` ; conserver copyrights Plozz et
  `LICENSE-EXCEPTION.md`.
- TestFlight / App Store / fastlane comme chemin de livraison.

## Un prompt à la fois

Exécuter **uniquement** le prompt demandé. Ne pas enchaîner des refactors,
des nettoyages « tant qu’on y est », ni élargir le produit. S’arrêter, résumer
au format ci-dessous, attendre le prochain prompt.

## Conventions Swift / SwiftUI

- Fichiers idéalement **< ~500 lignes** ; découper plutôt que grossir.
- Dans les vues : `.task(id:)` plutôt que `Task { }` nu.
- Pas d’accès `UserDefaults` (ni équivalent) directement dans un `body`.
- Réutiliser helpers, ownership, erreurs typées existants ; pas de chemin
  parallèle fetch / placeholder (voir `docs/page-loading-scaffold.md`).

## Tests

Préférer les tests de packages existants, module par module :

```bash
swift test --package-path <chemin-du-package>
```

Choisir le plus petit jeu qui couvre le risque. Ne pas présenter un run
partiel ou un skip comme une validation complète. Sans build tvOS / simulateur
Apple TV : le dire explicitement dans le résumé.

## Fin de prompt (obligatoire)

1. Fichiers créés / modifiés
2. Tests exécutés et résultat attendu
3. Non vérifié faute de build tvOS
4. Risques restants

Puis **arrêter**.
