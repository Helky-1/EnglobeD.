# Phase 5 — rapport

**TVOS_DEPLOYMENT_TARGET** : **26.0** (`Config/version.xcconfig`).  
Branche : `cursor/phase-5-finitions-afe7`.  
Aucun build tvOS exécuté sur cet agent.

## Décisions

| Sujet | Choix |
| --- | --- |
| TabView natif `Tab(...)` | **Non migré** — coquille custom (`NavigationRailShell` / TabView existant) trop couplée au lecteur plein écran, focus et stacks ; risque élevé, gain net faible. |
| Liquid Glass escape hatch Info.plist | **Non activé** — pas de régression bloquante prouvée sans device ; SDK applique déjà le look système aux contrôles standard. |
| Modules internes `Plozz*` | Conservés (hors scope renommage). |
| Keychain service `com.plozz.app.tokens` | Conservé pour ne pas invalider des tokens sideload existants ; loggers → `com.englobed.tv`. |

## Audit Liquid Glass / composants custom (partie 8)

Composants à surveiller sur device tvOS 26+ :

| Zone | Risque | Plan |
| --- | --- | --- |
| `plozzGlassPanel` / overlays Live TV | Double flou vs matériau système | Préférer `.glassEffect` / matériaux système derrière `#available` si API tvOS confirmée ; sinon matériau ultraThin + reduce transparency. |
| Hero pills / `HeroActionButtonStyle` | Déjà branchés `#available(tvOS 26)` | Garder repli opaque ; vérifier contraste sur vidéo. |
| Badges LIVE / cartes Twitch | Contraste | Voile/ombre sous texte ; respect reduce transparency. |
| Focus handmade (`SystemCardFocus`) | Conflit focus glass | Laisser focus système quand possible. |
| Overlays lecteur | Texte sur vidéo | Ne pas retirer les scrims. |

APIs récentes **non** adoptées faute de vérification device / doc ambigüe : listées comme « non utilisées » plutôt que risquées en CI.

## Dépréciations

Corrigées dans la phase : replis morts `< tvOS 26` (MeshGradient, Locale language, AV1).  
Reste à traiter sur Codemagic (SDK 27) : avertissements de dépréciation émergents — les lister au prochain build vert et corriger en commits séparés.

## TODO(Englobed) repérés

- Accroche Live TV channel → onglet Live TV depuis un hit recherche (stub `onSelectChannel`).
- Remplacer index canaux vide dans SearchTab par l’index IPTV réel (fenêtré).
- Publier lives Twitch suivis dans TopShelfPublisher (API `publish` Continue déjà là).

## Grep hors-scope

Des mentions Plex/Jellyfin/Seerr/iOS restent dans code legacy, attributions, tests et commentaires historiques. Les routes navigation Englobed n’exposent plus musique / downloads / watchlist / upcoming. Nettoyage exhaustif des chaînes internes = prompt ultérieur si demandé.

## Top Shelf + Signulous

`TopShelfContentBuilder.read` → `noContainer` / snapshot vide ⇒ `content == nil` ⇒ image statique brand ; `logFallbackIfNeeded` sans secret. Doc dans `docs/build-codemagic-signulous.md`.
