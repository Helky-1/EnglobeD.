# Twitch — spécification (phase 4)

Phase projet : **Twitch** (après Stremio). Document de périmètre, sans code.

## Objectif

Sur Apple TV : **login OAuth device code**, parcourir **lives** et
**catégories**, lire le **HLS**, afficher le **chat IRC**, choisir la
**qualité**, et proposer un mode **audio seul**.

## Inclus

- OAuth **device code** (affichage du code + URL sur le TV ; jeton en Keychain).
- Browse : catégories Twitch, lives en cours, chaîne suivie si l’API le permet.
- Lecture HLS via **GQL / usher** dans un module **isolé et remplaçable**
  (`TwitchKit`).
- Chat IRC (lecture / envoi selon capacités token).
- Sélection de qualité ; bascule audio seul.

## Exclus

- Client Twitch iOS/iPadOS.
- Dépendances hors demande explicite pour scraper / CDN non documentés.
- Secrets (`TWITCH_CLIENT_ID`, tokens) dans logs, commits ou fixtures.
- Remplacer le player global : Twitch réutilise `FeaturePlayback` / AetherEngine.

## Parcours utilisateur (cible)

1. Réglages → Connecter Twitch → device code.
2. Onglet / rail Twitch → catégorie ou live.
3. Lecture HLS ; overlay chat ; menu qualité / audio seul.
4. Déconnexion révoque / efface le jeton local.

## Modules

- `TwitchKit` — auth, GQL/usher, IRC, qualités (frontière de remplacement).
- UI Feature* mince au-dessus du kit.
- `FeaturePlayback` — session HLS.

Voir [architecture.md](architecture.md) et
[build-codemagic-signulous.md](build-codemagic-signulous.md) pour
`TWITCH_CLIENT_ID`.

## Critères de fin de phase

- Device login complet sur tvOS de test.
- Au moins un live HLS + chat + changement de qualité ou audio seul.
- Frontière TwitchKit testable / substituable sans toucher au shell entier.
- Aucune fuite de token dans les logs.
