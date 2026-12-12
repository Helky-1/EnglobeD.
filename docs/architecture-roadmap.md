# Architecture roadmap (Englobed)

File d’attente technique Plozz → Englobed. Complète
[architecture.md](architecture.md).

## Phases (état)

| Phase | Contenu | État |
| --- | --- | --- |
| **1–2** | Plateforme tvOS-only, identité Englobed, désossage modules feuilles, CI IPA, **AetherEngine amont 7.82.0** | **Fait** — [gutting-report.md](gutting-report.md), [engine-migration-7.82.md](engine-migration-7.82.md) |
| **3** | Stremio (`StremioKit` / Provider / Feature) | **Fait** — [stremio.md](stremio.md) |
| **4** | Twitch (`TwitchKit` / Feature) | **Fait** — [twitch.md](twitch.md) |
| **5** | tvOS 26, Top Shelf dégradé, l10n en+fr, polish | **Fait** — [phase5-report.md](phase5-report.md) |

## Ordre historique (référence)

### A. Navigation / mesure (baseline)

Invariants Home/détail (hero, focus, refresh) —
[feature-home/](feature-home/), [state-management.md](state-management.md).

### B. Désossage providers

Retrait Plex/Jellyfin/Emby/Silo, shares, musique, trackers, shells iOS —
[gutting-report.md](gutting-report.md).

### C. Stremio

`StremioKit` + `ProviderStremio` ; flux HTTP seulement — [stremio.md](stremio.md).

### D. Twitch

`TwitchKit` (GQL/usher isolé), device OAuth, chat, qualité — [twitch.md](twitch.md).

### E. Playback lifecycle

Sessions Stremio / IPTV / Twitch sur FeaturePlayback + **AetherEngine 7.82.0**
(`AetherEngineFeatures`). Écarts fork documentés —
[playback-engines.md](playback-engines.md).

### F. Package graph / CI

`scripts/verify-static.py`, Codemagic `englobed-tvos`, IPA non signée +
contrôles Frameworks Aether* —
[build-codemagic-signulous.md](build-codemagic-signulous.md).

## Suite possible (hors prompt courant)

- Scrub reliquats Plex/Trakt dans `FeatureProfiles` / fixtures
- Validation device de [engine-migration-test-plan.md](engine-migration-test-plan.md)
- Options moteur non activées (EWA Lanczos, traits TrueHD/DTS:X/DualLayer…)
- Renommage types internes `Plozz*` (non requis)

## Acceptation

Chaque étape : comportement observé, tests module, mention explicite de ce qui
n’est pas vérifié sans tvOS. Pas d’élargissement hors `CLAUDE.md`.
