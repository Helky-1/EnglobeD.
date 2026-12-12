# Build Codemagic + signature Signulous

Englobed se distribue en **sideload** : IPA non signée produite en CI
(Codemagic), puis signée avec **Signulous**. Ce n’est pas un chemin
TestFlight / App Store / fastlane.

## Version minimale tvOS (source unique)

| Clé | Fichier | Valeur phase 5 |
| --- | --- | --- |
| `TVOS_DEPLOYMENT_TARGET` | [`Config/version.xcconfig`](../Config/version.xcconfig) | **26.0** |
| `MARKETING_VERSION` | même fichier | `0.1` (ajuster ici uniquement) |

`project.yml` (`options.deploymentTarget.tvOS` + réglages) et les
`Package.swift` (`.tvOS(.v26)`) **doivent** rester alignés sur ce fichier.
Toute API plus récente que 26.0 doit être derrière `#available(tvOS X, *)`
avec repli fonctionnel.

Build number (`CFBundleVersion`) :

1. `$BUILD_NUMBER` Codemagic (préféré en CI), ou
2. `$PLOZZ_BUILD_NUMBER` / compteur de commits via `tools/generate-project.sh`,
3. sinon le fallback de `Config/version.xcconfig`.

## Prérequis

- Projet généré via XcodeGen (`tools/generate-project.sh`).
- Moteur : dépendance locale `Packages/AetherEngineFeatures` → amont
  AetherEngine **7.82.0** (trait `DolbyVisionFelCurves` uniquement). Voir
  [playback-engines.md](playback-engines.md).
- Vérificateur : `scripts/verify-static.py`.
- Script IPA : `scripts/make-ipa.sh`.
- Compte Codemagic et app **Signulous** (re-signature sideload).

## Variables d’environnement

Ne jamais committer ces valeurs. Groupe Codemagic **`englobed`** :

| Variable | Usage |
| --- | --- |
| `TWITCH_CLIENT_ID` | Client OAuth Twitch (device code) ; vide → UI « non configuré » |
| `TMDB_BEARER_TOKEN` | Métadonnées / artwork TMDB ; vide → fallback désactivé |
| `BUILD_NUMBER` | Injecté par Codemagic dans `CFBundleVersion` |

Secrets de signing Signulous restent dans Signulous — pas dans le dépôt.

## Toolchain Xcode

`codemagic.yaml` utilise `xcode: latest` (SDK tvOS 27 / Xcode 27.x quand
disponible). En cas de régression de compilation liée au SDK :

1. Consulter [Codemagic Xcode versions](https://docs.codemagic.io/yaml-basic-configuration/managing-xcode-versions/).
2. Épingler explicitement, par exemple `xcode: 27.0` (ou la dernière 27.x
   connue bonne).
3. Documenter le pin dans le commentaire d’en-tête du workflow et rouvrir
   `latest` après correction.

`SWIFT_VERSION` (5.9) et `SWIFT_STRICT_CONCURRENCY` (complete) ne sont **pas**
migrés dans cette phase.

## Pas à pas Codemagic

1. Lier le dépôt Englobed dans Codemagic.
2. Workflow **`englobed-tvos`** (`codemagic.yaml`) : toolchain latest (**Xcode
   27+** requis par AetherEngine 7.82.0), pas de cible iOS.
3. Attacher le groupe **`englobed`**.
4. Étapes (ordre) :
   1. **Warn** secrets manquants (`TWITCH_CLIENT_ID`, `TMDB_BEARER_TOKEN`) —
      non bloquant.
   2. **`python3 -I scripts/verify-static.py`** — fail-fast avant le build
      coûteux (imports, Package.swift ↔ project.yml, modules retirés,
      `ProviderKind`).
   3. Install XcodeGen (`brew`).
   4. `scripts/check-localization.sh` (en + fr uniquement).
   5. Tests unitaires (`ignore_failure: true` — ne bloquent pas l’IPA).
   6. `scripts/make-ipa.sh` → artefacts `build/Englobed-<version>-<build>.ipa`
      + `.xcarchive`.
5. Vérifier dans l’IPA :
   - `Payload/Englobed.app/PlugIns/*TopShelf*` et bundle id extension =
     `<BUNDLE_ID>.TopShelf` ;
   - `Frameworks/` contient les frameworks Aether/libav* attendus
     (`libavcodec`, `libavformat`, `libavutil`, `libswscale`, `libswresample`,
     `libavfilter`) — Signulous re-signe chaque framework embarqué ;
   - `Info.plist` présent dans l’app et l’extension.

## Import dans Signulous

1. Télécharger l’IPA non signée depuis Codemagic.
2. Signulous → importer l’IPA.
3. Certificat + profil **entreprise / sideload** tvOS (app + extension).
4. Signer (frameworks embarqués inclus si demandé).
5. Installer sur Apple TV (Mac / Wi‑Fi / USB selon setup).

## Limites sous signature entreprise / sideload

| Capacité | Comportement attendu |
| --- | --- |
| **Top Shelf + App Group** | Peut être inaccessible. L’extension **doit** alors afficher le contenu **statique** (visuel brand) sans crash ; la raison est journalisée sans secret (`noContainer` / snapshot vide). |
| **Keychain partagé** | Peut échouer sous le même profil ; la lecture in-app (Stremio / Twitch / IPTV) n’en dépend pas pour Top Shelf. |
| **Révocation certificat** | Réinstaller après re-signature Signulous. |
| CloudKit / Push / Associated Domains | Hors besoin Englobed sideload. |

La **lecture** (HTTP Stremio, IPTV, HLS Twitch) ne dépend pas de Top Shelf.
Voir aussi [unsigned-ipa-signing.md](unsigned-ipa-signing.md).

## Vérifications

- IPA Codemagic s’installe après Signulous sur une Apple TV de test.
- Twitch device login et un flux Stremio HTTP / chaîne IPTV démarrent.
- Top Shelf : dynamique si App Group OK ; sinon image statique, pas d’erreur
  utilisateur.
- Aucun secret dans les logs CI ni l’artefact texte.
