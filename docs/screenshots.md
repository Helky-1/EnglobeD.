# Screenshots (Englobed / tvOS)

Captures pour doc et preuves de PR. **tvOS / Apple TV uniquement** — pas de
galeries iPhone/iPad ni marketing App Store.

## Emplacement

Sources et provenance sous `docs/assets/screenshots/` (voir
`provenance.json` / `media-credits.json` s’ils existent). Les portraits
contributeurs restent sous `docs/assets/contributors/` (crédits Plozz
conservés).

## Préparer une capture

1. Build / sideload Englobed sur simulateur Apple TV ou device.
2. Scénario déterministe (compte de test, playlist, addon) — pas de contenu
   tiers non attribué dans une capture publiée.
3. Préférer une résolution stable ; éviter overlays de debug.
4. Déposer sous `docs/assets/screenshots/` et mettre à jour la provenance si
   la capture est publiée.

Captures manuelles ou via le simulateur/device ; les anciens scripts
`readme-shots` / App Store shots ont été retirés (hors périmètre Englobed).

## Publication

- Créditer les médias de démo ; Englobed ne fournit aucun contenu.
- Pas de tokens, URLs credentialisées, ni PII dans les images.
- Les PRs UI doivent lier captures / enregistrements quand le changement est
  visible.
