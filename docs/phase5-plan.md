# Phase 5 — plan (finitions)

**TVOS_DEPLOYMENT_TARGET** : **26.0** (défaut du prompt ; non surchargé par l’utilisateur).  
Compile cible : SDK/Xcode « latest » (tvOS 27 / Xcode 27.x sur Codemagic).  
Branche : `cursor/phase-5-finitions-afe7`.

## État actuel (audit)

| Zone | Constat |
| --- | --- |
| **Navigation** | Coquille custom (`NavigationRailShell` / `TabView` + destinations). `englobedTabBar()` = Accueil, Live TV, Twitch, Réglages — **Recherche absente**. Destinations legacy (watchlist, upcoming, music, libraries) encore dans le modèle. |
| **Profils** | `ProfileFlowModel` affiche le sélecteur si `profiles.count > 1` ou PIN — comportement multi-profil OK ; à verrouiller pour 1 profil sans sélecteur forcé. |
| **Recherche** | `SearchViewModel` agrège comptes média / Seerr (350 ms). Pas encore de sections indépendantes Stremio / Live TV / Twitch ni debounce 300 ms. |
| **Marque** | `CFBundleDisplayName` = Englobed ; schéma URL défaut `plozz` ; App Group `group.com.englobed.tv` ; logger Top Shelf `com.plozz.app` ; textes UI « Plozz » encore nombreux ; assets PlozzWordmark / BrandPreview* ; `PlozzTheme` = type interne (OK si non affiché). |
| **À propos** | Diagnostics / help existants ; pas d’écran À propos Englobed + licences tierces dédié. |
| **Icônes** | Brand assets présents (imagestacks App Icon + Top Shelf) — provenance Plozz à remplacer par placeholders « E ». |
| **Top Shelf** | Snapshot App Group + builder sectionné/carousel. Pas de repli statique explicite si conteneur inaccessible sous Signulous. Schéma deep link `plozz`. |
| **Localisation** | `Localizable.xcstrings` ~5886 clés, **39 langues** ; `developmentLanguage: en`. InfoPlist encore « Plozz / Jellyfin / Emby ». |
| **Toolchain** | `deploymentTarget` **18.0** partout (`project.yml`, `Package.swift`). Codemagic `xcode: latest` déjà. ATS `NSAllowsArbitraryLoads` déjà true. Bonjour Jellyfin/Emby/SMB encore déclarés. |
| **CI** | `make-ipa.sh` archive + zip ; pas de contrôle PlugIns / version marketing unique / check localisation. |
| **Liquid Glass** | Branches `#available(tvOS 26…)` déjà dans Hero/LiveTV/CoreUI. Repli matériaux à auditer ; pas de clé plist de désactivation activée. |

## Écarts → changements ordonnés

1. **Toolchain** — Centraliser `TVOS_DEPLOYMENT_TARGET=26.0` (XcodeGen + Package.swift + packages locaux) ; doc Codemagic ; retirer replis morts `< 26` quand sûrs.
2. **Navigation** — Ajouter Recherche aux 5 onglets ; états vides (Stremio / playlist / Twitch) ; conserver coquille custom (risque élevé d’une migration `Tab { }` native sur `MainTabView` ~2k lignes) ; justification dans le rapport.
3. **Recherche globale** — Agrégateur sections indépendantes + debounce 300 ms + `.task(id:)` ; focus clavier → première section.
4. **Identité** — Chaînes visibles, UA, notifications, schéma `englobed`, About + licences ; conserver LICENSE / NOTICE / copyrights.
5. **Assets** — Script placeholders Pillow ; retirer marque Plozz des brand assets.
6. **Top Shelf** — Contenu Continue Stremio + lives Twitch ; repli image statique si App Group vide ; schéma `englobed` ; doc Signulous.
7. **Localisation** — Ne garder `en`/`fr` ; script `check-localization.sh` ; purge clés orphelines hors-scope quand détectables.
8. **Design récent** — Audit composants custom ; corrections ciblées derrière `#available` ; pas d’échappatoire plist sauf régression bloquante.
9. **Perf** — Signposts lancement / détail / play ; clients paresseux ; budgets documentés.
10. **A11y** — Labels VO, reduce motion/transparency, focus visible.
11. **Plist / privacy / entitlements** — ATS commenté ; LAN description Englobed ; trim Bonjour ; PrivacyInfo ; secrets env.
12. **CI** — Workflow commenté, check loca, IPA versionnée, post-check PlugIns, doc Signulous complète, README final.
13. **Nettoyage** — grep hors-scope ; tests unitaires routage / search / loca / Top Shelf / formateurs.

## Risques de compilation (Codemagic / SDK récent)

- Bump 18 → 26 : APIs retirées / dépréciations forcées ; bisect via commits séparés d’adoption.
- `Tab` API moderne / matériaux glass : signatures à vérifier sur developer.apple.com ; sinon ne pas adopter.
- Localisation : catalogue volumineux — prune scripté (pas d’édition manuelle ligne à ligne).
- Top Shelf sous signature entreprise : App Group peut échouer → repli obligatoire testé unitairement.
- Pas de SDK tvOS sur cet agent : **aucun build réel** ; seuls `swift test` packages purs / Linux où possible.

## Décisions figées

- **Ne pas** migrer vers `TabView { Tab(...) }` dans cette phase (gain net faible vs risque de régression focus / lecteur plein écran).
- **Ne pas** renommer modules/types internes `Plozz*` / `EnginePlozzigen`.
- **Ne pas** mélanger AetherEngine amont (prompt E) ici.
