# IPA non signée → Signulous (Englobed)

Englobed livre une **IPA tvOS non signée** (Codemagic / `scripts/make-ipa.sh`,
helper historique `tools/build-unsigned-ipa.sh tvos`), puis la signe en
**sideload** avec **Signulous**. Voir
[build-codemagic-signulous.md](build-codemagic-signulous.md).

## Contenu typique de l’artefact

Le build snapshot les sources suivies, évite d’embarquer des secrets locaux,
construit avec `CODE_SIGNING_ALLOWED=NO`, et produit un binaire / extension
**non signés**. Pas de `embedded.mobileprovision` dans l’IPA CI.

| Élément | État attendu |
| --- | --- |
| `Info.plist` | Complet (ATS, usages réseau locaux si encore présents, etc.) |
| Exécutable app / extension | Non signé |
| `AetherEngine.framework` + FFmpeg | Présents ; signatures ad hoc d’origine possibles sur prébuilts |
| Profil / entitlements d’équipe | Absents jusqu’à Signulous |

## Ce que la re-signature change

Signulous (ou équivalent) applique certificat + profil. Tout entitlement non
accordé par le profil **disparaît** à l’exécution.

| Capacité | Risque sideload / entreprise |
| --- | --- |
| **Top Shelf** (App Groups) | Peut rester vide |
| **CloudKit / iCloud** | Sync multi-appareils souvent indisponible |
| Push / Associated Domains | Hors besoin typique Englobed |

La **lecture** (HTTP Stremio, IPTV, HLS Twitch via AetherEngine) ne dépend pas
de Top Shelf ni de CloudKit. Une régression de lecture pointe plutôt vers
packaging frameworks / ATS / secrets absents.

## Vérifications

```bash
# Après Signulous, sur une machine de build macOS :
codesign -dv --verbose=4 /path/to/Payload/*.app
```

- Installation sur Apple TV de test.
- Un flux Stremio HTTP, une chaîne IPTV, ou un live Twitch démarre.
- Aucun secret dans les logs CI ni dans des fichiers texte de l’artefact.

## Risques résiduels

- Profil wildcard vs App ID explicite : entitlements limités.
- Frameworks embarqués mal re-signés → crash au lancement ou à l’ouverture
  moteur.
- Clés `TWITCH_CLIENT_ID` / `TMDB_BEARER_TOKEN` manquantes → intégrations
  désactivées, pas forcément un échec de build.
