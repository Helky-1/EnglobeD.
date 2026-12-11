# Performance debugging (Englobed / tvOS)

Mesurer le **même workload** avant/après. Une durée de test n’est pas une preuve
de perf app. Cible Apple TV / tvOS ; ignorer scénarios iPhone/iPad et bibliothèques
serveur hors scope.

## Méthode

1. Nommer le scénario (ex. ouverture détail Stremio, zapping IPTV, scroll Home).
2. Fixer device / simulateur, build, compte, données.
3. Capturer CPU, mémoire, I/O, annulation — pas seulement le wall clock.
4. Un seul levier par expérience.
5. Le benchmark doit **terminer le travail prévu** pour compter.

Labo et workloads : [performance-lab.md](performance-lab.md).

## Signaux utiles

- First paint Home / hero (pas de blank après snapshot).
- Temps jusqu’à première frame lecture (HTTP / HLS).
- Hitching au retour Home après détail (tasks page non annulées).
- Croissance mémoire sur zapping IPTV / lives Twitch.

Télémétrie opt-in historique (`PLZXFAN_STDOUT=1`, tags `HOME*`, `DETAIL*`) —
counts/hashes seulement, jamais titres/URLs/secrets.

## Hors scope

Matrices multi-serveurs Plex/Jellyfin, shares, musique, téléchargements iOS,
TestFlight gates. Ne pas créer de probes background non bornés.
