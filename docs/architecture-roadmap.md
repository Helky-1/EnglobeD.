# Architecture roadmap (Englobed)

File d’attente technique pendant la migration Plozz → Englobed. Complète
[architecture.md](architecture.md) et les phases README (CI → désossage →
Stremio → Twitch → finitions).

## Ordre recommandé

### A. Navigation / mesure (baseline)

Conserver les invariants Home/détail (hero, focus, refresh). Guides
[feature-home/](feature-home/), [state-management.md](state-management.md).

### B. Désossage providers

Retirer ou isoler Plex/Jellyfin/Emby/Silo, shares, musique, trackers, shells
iOS. Ne pas casser IPTV ni le player.

### C. Stremio

`StremioKit` + `ProviderStremio` ; flux HTTP seulement. Spec :
[stremio.md](stremio.md).

### D. Twitch

`TwitchKit` (GQL/usher isolé), device OAuth, chat, qualité. Spec :
[twitch.md](twitch.md).

### E. Playback lifecycle

Unifier sessions Stremio / IPTV / Twitch sur FeaturePlayback / AetherEngine.
Éviter les chemins share/disc hérités.

### F. Package graph / CI

Codemagic + IPA non signée ; élaguer suites fastlane/multi-provider quand le
désossage le permet. [build-codemagic-signulous.md](build-codemagic-signulous.md).

## Acceptation

Chaque étape : comportement observé, tests module, mention explicite de ce qui
n’est pas vérifié sans tvOS. Pas d’élargissement hors CLAUDE.md.
