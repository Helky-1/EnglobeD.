# Performance lab (Englobed / tvOS)

Principes du labo hérité, recentrés sur Englobed.

## Règles

- Workloads **comparables** et **complets** (le run doit finir son travail).
- Un levier à la fois ; conditions device/OS/build documentées.
- Annulation et bornes : pas de serveurs temporaires ou probes orphelins.
- Résultats : CPU / mémoire / I/O / latence perçue — pas une seule métrique
  wall-clock de suite de tests.

## Workloads cibles

| ID | Scénario |
| --- | --- |
| H1 | Cold start → Home avec snapshot |
| H2 | Scroll rails Home + focus |
| D1 | Ouverture détail titre Stremio |
| P1 | Start lecture flux HTTP |
| L1 | Tune chaîne IPTV + zapping × N |
| T1 | Start live Twitch HLS + chat |

Retirer / ignorer les workloads legacy serveur, share, musique, iOS.

## Rapport

Avant/après, commande ou recette, hardware, ce qui n’a pas tourné faute de
tvOS, risques. Voir [performance-debugging.md](performance-debugging.md).
