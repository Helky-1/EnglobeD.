# IPTV troubleshooting history (Englobed)

Référence courte pour investigations futures — **pas une spécification**.
Issu de l’historique Live TV Plozz ; filtré pour **M3U + XMLTV** sur tvOS.
Leçons : [live-tv-prototype.md](live-tv-prototype.md). Routage :
[playback-engines.md](playback-engines.md#iptv-live).

## Symptômes utiles

| Problème passé | Piste |
| --- | --- |
| Playlists rejetées / headers perdus / faux canaux | Parser M3U, placeholders, HTML login vs média |
| Canaux classés films / absents de Live TV | Classification extension vs live ; admission IPTV |
| Refresh « sans effet » / playlists events vides | Erreurs empty vs invalid ; refresh UI → provider |
| Canaux sauvés absents pendant refresh lent | Catalog commité vs fraîcheur |
| Guide manquant / chargement infini | XMLTV / fallback guide ; comptes sans guide |
| HLS redirigé qui casse | Session playlist, renouvellement URL, headers cross-origin |
| Crash stop/cancel | Barrier HTTP lifecycle / probe |
| Zapping qui chevauche | Drain connexions, sérialisation Watch |
| Erreur générique | Diagnostics typés + redactés |

Les chemins **Xtream** / canaux serveur Plex-Jellyfin peuvent encore exister
dans le code hérité : ne pas les élargir comme produit Englobed.

## Scale

Grandes playlists : coût d’import, teardown SQLite, journaux bornés — utiles
quand le rapport parle lenteur/stockage plutôt que decode.

## Limites

Les validations historiques multi-plateformes Plozz ne remplacent pas une
preuve sideload Englobed sur Apple TV.
