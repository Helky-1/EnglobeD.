# Build Codemagic + signature Signulous

Englobed se distribue en **sideload** : IPA non signée produite en CI
(Codemagic), puis signée avec **Signulous**. Ce n’est pas un chemin
TestFlight / App Store / fastlane.

## Prérequis

- Projet généré via XcodeGen (`tools/generate-project.sh`).
- Script IPA prévu : `scripts/make-ipa.sh` (migration ; l’helper historique
  `tools/build-unsigned-ipa.sh tvos` peut encore exister dans l’arbre).
- Compte Codemagic et app **Signulous** (ou flux équivalent de re-signature).

## Variables d’environnement

Ne jamais committer ces valeurs. Les injecter dans Codemagic (groupe de
variables **`englobed`**) et/ou le poste de signature :

| Variable | Usage |
| --- | --- |
| `TWITCH_CLIENT_ID` | Client OAuth Twitch (device code) |
| `TMDB_BEARER_TOKEN` | Métadonnées / artwork TMDB |

Autres secrets de signing Signulous (certificat, profil, mot de passe) restent
dans Signulous / le coffre CI — pas dans le dépôt.

## Pas à pas Codemagic

1. Créer / lier le dépôt Englobed dans Codemagic.
2. Configurer le workflow **tvOS** : toolchain Xcode compatible, pas de cible
   iOS.
3. Attacher le groupe de variables **`englobed`** (`TWITCH_CLIENT_ID`,
   `TMDB_BEARER_TOKEN`, …).
4. Étapes typiques :
   - checkout ;
   - `tools/generate-project.sh` (ou équivalent CI) ;
   - `scripts/make-ipa.sh` → artefact **IPA non signée** ;
   - publier l’artefact du build (téléchargement manuel ou stockage CI).
5. Vérifier que l’IPA contient le binaire tvOS, les frameworks AetherEngine /
   FFmpeg, et **aucune** signature d’équipe attendue pour la distribution
   store.

## Import dans Signulous

1. Télécharger l’IPA non signée depuis Codemagic.
2. Ouvrir Signulous → importer l’IPA.
3. Choisir certificat + profil de provisioning **entreprise / sideload**
   adaptés à tvOS.
4. Signer (y compris frameworks embarqués si l’outil le demande).
5. Installer sur Apple TV via le canal sideload habituel (Wi‑Fi / USB / MDM
   selon votre setup).

Ne pas réutiliser des lanes fastlane / TestFlight Plozz pour Englobed.

## Limites sous signature entreprise / sideload

Certaines capacités Apple exigent des entitlements que beaucoup de profils
entreprise ou wildcards **ne accordent pas** :

| Capacité | Risque |
| --- | --- |
| **Top Shelf** (App Groups) | Peut rester vide si le groupe d’apps n’est pas provisionné |
| **CloudKit / iCloud** | Sync multi-appareils peut être indisponible |
| Associated Domains / push | Hors besoin Englobed sideload typique |

La **lecture** (HTTP Stremio, IPTV, HLS Twitch via AetherEngine) ne dépend pas
de Top Shelf ni de CloudKit. Documenter toute régression de lecture comme un
bug packaging / frameworks, pas comme une limite Top Shelf.

Détail historique sur le contenu d’une IPA non signée et ce qu’une
re-signature remplace : [unsigned-ipa-signing.md](unsigned-ipa-signing.md).

## Vérifications

- L’IPA Codemagic s’installe après Signulous sur une Apple TV de test.
- Twitch device login et un flux Stremio HTTP / chaîne IPTV démarrent.
- Aucun secret n’apparaît dans les logs CI ni dans l’artefact texte.
