# Documentation Englobed

Index de la doc produit / technique. Client **tvOS** : Stremio + IPTV + Twitch
(fork de Plozz, sideload). Voir aussi [AGENTS.md](../AGENTS.md),
[CLAUDE.md](../CLAUDE.md), [README.md](../README.md).

## Produit et architecture

| Doc | Contenu |
| --- | --- |
| [architecture.md](architecture.md) | Modules cibles et flux Home / Live TV / Twitch / Lecture |
| [architecture-roadmap.md](architecture-roadmap.md) | Roadmap technique (nettoyée Englobed) |
| [stremio.md](stremio.md) | Spécification phase 3 — Stremio |
| [twitch.md](twitch.md) | Spécification phase 4 — Twitch |
| [METADATA_ARCHITECTURE.md](METADATA_ARCHITECTURE.md) | Métadonnées / TMDB |
| [CONTEXT.md](../CONTEXT.md) | Glossaire Home / sources |

## Build et signature

| Doc | Contenu |
| --- | --- |
| [build-codemagic-signulous.md](build-codemagic-signulous.md) | CI Codemagic, groupe `englobed`, Signulous |
| [unsigned-ipa-signing.md](unsigned-ipa-signing.md) | Contenu IPA non signée et limites sideload |
| [apple-maintenance-windows.md](apple-maintenance-windows.md) | Leases / fenêtres de build Apple |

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
| [playback-engines.md](playback-engines.md) | AetherEngine / lecture |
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
