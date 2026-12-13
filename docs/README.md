# Documentation Englobed

Index de la doc produit / technique. Client **tvOS** : Stremio + IPTV + Twitch
(fork de Plozz, sideload). Voir aussi [AGENTS.md](../AGENTS.md),
[CLAUDE.md](../CLAUDE.md), [README.md](../README.md).

## État actuel (post phases 1–5 + moteur 7.82.0)

| Domaine | État |
| --- | --- |
| Désossage Plozz (iOS, serveurs, shares, trackers, musique…) | Fait — [gutting-report.md](gutting-report.md) |
| Stremio (`StremioKit` / `ProviderStremio` / FeatureStremio*) | Fait — [stremio.md](stremio.md) |
| Twitch (`TwitchKit` / FeatureTwitch*) | Fait — [twitch.md](twitch.md) |
| Finitions tvOS 26 / Top Shelf / l10n en+fr | Fait — [phase5-report.md](phase5-report.md) |
| AetherEngine **amont 7.82.0** via `Packages/AetherEngineFeatures` | Fait — [engine-migration-7.82.md](engine-migration-7.82.md) |
| CI Codemagic + IPA Signulous | Prêt — [build-codemagic-signulous.md](build-codemagic-signulous.md) |

## Produit et architecture

| Doc | Contenu |
| --- | --- |
| [architecture.md](architecture.md) | Modules et flux Home / Live TV / Twitch / Lecture |
| [architecture-roadmap.md](architecture-roadmap.md) | Roadmap (phases marquées) |
| [gutting-report.md](gutting-report.md) | Désossage + cleanup cursor P0–P8 : graphe, risques, garde Jellyfin |
| [stremio.md](stremio.md) | Spécification Stremio |
| [stremio-integration-design.md](stremio-integration-design.md) | Design d’intégration Stremio |
| [twitch.md](twitch.md) | Spécification Twitch |
| [twitch-integration-design.md](twitch-integration-design.md) | Design d’intégration Twitch |
| [METADATA_ARCHITECTURE.md](METADATA_ARCHITECTURE.md) | Métadonnées / TMDB |
| [CONTEXT.md](../CONTEXT.md) | Glossaire Home / sources |
| [phase5-plan.md](phase5-plan.md) / [phase5-report.md](phase5-report.md) | Plan et rapport phase 5 |

## Build et signature

| Doc | Contenu |
| --- | --- |
| [build-codemagic-signulous.md](build-codemagic-signulous.md) | CI Codemagic (`verify-static` → IPA), Signulous |
| [unsigned-ipa-signing.md](unsigned-ipa-signing.md) | Contenu IPA non signée et limites sideload |
| [apple-maintenance-windows.md](apple-maintenance-windows.md) | Leases / fenêtres de build Apple |

Scripts clés : `scripts/verify-static.py`, `scripts/make-ipa.sh`,
`scripts/check-localization.sh`, `tools/generate-project.sh`.

## UI, état, Home

| Doc | Contenu |
| --- | --- |
| [swiftui-guidelines.md](swiftui-guidelines.md) | SwiftUI / focus tvOS / hero |
| [state-management.md](state-management.md) | Ownership, annulation, tests |
| [page-loading-scaffold.md](page-loading-scaffold.md) | Scaffold de chargement de pages |
| [feature-home/](feature-home/) | Home, hero, rails, refresh, bibliothèque |
| [screenshots.md](screenshots.md) | Captures tvOS |

## Live TV / IPTV / lecture

| Doc | Contenu |
| --- | --- |
| [iptv-history.md](iptv-history.md) | Historique IPTV (contexte, pas spec) |
| [live-tv-reliability.md](live-tv-reliability.md) | Fiabilité Live TV |
| [live-tv-prototype.md](live-tv-prototype.md) | Leçons prototype Live TV |
| [playback-engines.md](playback-engines.md) | AetherEngine amont 7.82.0 / lecture |
| [engine-migration-7.82.md](engine-migration-7.82.md) | Inventaire API fork → amont |
| [engine-migration-test-plan.md](engine-migration-test-plan.md) | Checklist device post-build |
| [subtitle-audio-roadmap.md](subtitle-audio-roadmap.md) | Sous-titres / audio |
| [airplay-audio-recovery.md](airplay-audio-recovery.md) | Récupération audio AirPlay |

## Qualité

| Doc | Contenu |
| --- | --- |
| [testing-policy.md](testing-policy.md) | Politique de tests |
| [performance-lab.md](performance-lab.md) | Labo perf |
| [performance-debugging.md](performance-debugging.md) | Debug perf |
| [localization.md](localization.md) | Chaînes source |
| [translations.md](translations.md) | Pipeline de traduction |

## Hors doc (supprimé du dépôt Englobed)

Anciennes pages Plozz (Discord bridge, media share, music, discovery UX,
provider playback matrices, per-branch builds, website, triage, disk reclaim,
agent device debugging, release versioning) — hors périmètre Englobed.
