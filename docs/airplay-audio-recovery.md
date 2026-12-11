# AirPlay audio recovery (héritage, tvOS)

Notes d’un correctif AVPlayer + AirPlay 2 (HomePod) issu de Plozz. Le chemin
**musique** (serveurs / progressive download) est **hors scope Englobed** ; les
techniques restent utiles si la **vidéo** tvOS route vers un sink AirPlay via
AVPlayer / AetherEngine.

## Symptôme (historique)

Seek / skip → silence haut-parleur alors que `timeControlStatus == .playing`.
Souvent **zéro** événement → la récupération doit être **préventive** +
auto-réparation.

## Causes utiles à retenir

- Renégociation AirPlay sur changement d’item / seek pendant une fenêtre courte.
- `play()` trop tôt dans cette fenêtre → drop silencieux.

## Mitigations qui ont marché (vidéo)

- Éviter les avances d’item agressives pendant renégociation.
- Re-assert play borné après seek si le sink est AirPlay.
- Ne pas spammer ; respecter annulation et fin de session.

Détail moteur : [playback-engines.md](playback-engines.md). Ne pas réintroduire
une bibliothèque musique pour « valider » ce doc.
