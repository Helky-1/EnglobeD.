# Subtitles & audio roadmap (Englobed)

Roadmap héritée recentrée : Englobed affiche sous-titres / audio pour
**Stremio** (addons + sidecars HTTP), **IPTV** si présents, **Twitch**
(généralement audio live / peu de subs).

## Déjà utile à conserver

- Overlay sous-titres possédé par l’app (`SubtitleOverlayView`) — pas le moteur.
- Modèle de cues unifié (SRT/VTT/ASS) dans CoreModels.
- Policies audio / sous-titres par type de contenu (réglages profil).
- Indicateur audio = piste **réellement** active côté moteur.

## Cible Englobed

| Piste | Contenu |
| --- | --- |
| Stremio | Flux HTTP + sous-titres addon ; pas de cross-server Plex↔Jellyfin |
| IPTV | Softsubs si fournis ; sinon piste embarquée |
| Twitch | Piste audio live ; qualité / audio seul (voir [twitch.md](twitch.md)) |

## Hors scope

- Auto-download OpenSubtitles / caches cross-serveurs média.
- Mémoire « per-series across Plex/Jellyfin ».
- Chemins iOS PiP / téléchargements offline.

## Prochaines étapes

1. Brancher les sous-titres addon Stremio sur l’overlay existant.
2. Vérifier IPTV ne régresse pas le silence / piste audio.
3. Twitch : sélecteur qualité + audio seul sans casser l’overlay.
