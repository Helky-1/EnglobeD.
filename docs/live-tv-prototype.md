# Live TV prototype — leçons (Englobed)

Notes historiques du prototype Live TV Plozz, **filtrées** pour Englobed
(IPTV M3U + XMLTV sur tvOS). Ce n’est pas une spécification. Détail
chronologique des incidents : [iptv-history.md](iptv-history.md).

## Ce qui reste pertinent

- **M3U ≠ guide** — import chaînes et EPG (XMLTV) ont des chemins et échecs
  distincts.
- **Disponibilité ≠ fraîcheur** — un refresh lent ne doit pas vider les chaînes
  déjà commitées.
- **Redirects HLS** — politiques login/catalog ≠ politiques playback ; session
  playlist et renouvellement d’URL.
- **Zapping** — sérialiser / drainer les connexions ; éviter courses
  stop/start.
- **Diagnostics** — erreurs typées, preuves redactées ; ne pas remplacer une
  preuve utile par un échec générique.
- **Scale** — grandes playlists : copies de publication, stockage catalog,
  teardown SQLite borné.

## Hors leçons Englobed

- Chaînes « serveur » Plex/Jellyfin/Emby, Multiview iPad, Xtream comme produit
  cible (le code hérité peut encore en parler ; ne pas élargir le scope).
- Validations TestFlight / iOS comme preuve Englobed.

## Fiabilité courante

Voir [live-tv-reliability.md](live-tv-reliability.md) et le routage
[playback-engines.md](playback-engines.md#iptv-live).
