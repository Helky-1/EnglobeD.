# Live TV reliability (Englobed / IPTV)

Priorités : lecture saine ininterrompue, recovery bornée, erreurs utiles, guides
corrects. Contexte : [iptv-history.md](iptv-history.md),
[live-tv-prototype.md](live-tv-prototype.md),
[playback-engines.md](playback-engines.md#iptv-live).

## Invariants

- Un refresh en échec conserve le dernier catalogue / fenêtre guide « good ».
- Une révocation d’auth ne laisse pas accéder à des données périmées comme si
  elles étaient autorisées.
- L’échec guide ne coupe pas un stream non lié.
- Guide vide réussi ≠ erreur ≠ couverture non demandée.
- Stop : zéro requête possédée résiduelle ; pause intent préservée.
- Pas de nouveau moteur / retry storm « pour matcher » un autre player.

## Décisions à garder (IPTV)

- Cache guide compte-scoped avec expiration courte ; respecter no-store.
- Retry-After strict ; préserver le cooldown le plus long.
- Classifier 503 capacity / HTML-as-media sans second GET bavard.
- Budget de retune limité, recrédité seulement après lecture saine prolongée.
- Parser XMLTV tolérant (`tvg-url`, timezones) sans deviner les noms.

## Hors décisions Englobed

- Shutdown tuners **Plex**, schedules « library channels » serveur, sync CloudKit
  comme exigence sideload.
- Preuves iOS / TestFlight comme acceptation Englobed.

## Prochaines preuves

| Sujet | Critère |
| --- | --- |
| Fault playback | Discontinuities / keyframes couverts ; images qui avancent |
| Providers réels | Feeds M3U/XMLTV autorisés sur hardware ; audio OK |
| Guide revalidation | 304 conserve génération ; changements = full response |

Mesurer avec [performance-lab.md](performance-lab.md) et
[testing-policy.md](testing-policy.md).
