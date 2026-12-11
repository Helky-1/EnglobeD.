# TwitchKit

API **Twitch** pour Englobed : Helix, Device Flow, HLS (proxys / Usher / VOD delay), chat IRC (tvOS 18+).

Porté depuis l’ancien dépôt Helky-1/Englobed (`Packages/TwitchKit`), sans UI.

## Rôle

- Auth Device Flow + stockage token (Keychain)
- Helix : Following, trending, categories, streams live, search
- Résolution playlist HLS / qualités (proxys community → repli selon mode anti-pub)
- Client chat IRC anonyme (lecture seule)

## Ne fait pas

- UI Twitch / overlay chat / lecteur (Feature* / FeaturePlayback)
- Injection du `TWITCH_CLIENT_ID` (build / Info.plist / env)
- Envoi de messages chat
- VOD Twitch hors live, clips, MultiView

## Dépendances

Aucune dépendance SPM externe. Frameworks système uniquement : Foundation, CryptoKit, Security.

Le Client ID est fourni par l’hôte au runtime (`TwitchClientID` dans Info.plist ou `TWITCH_CLIENT_ID`).

## Tests

```bash
swift test --package-path Packages/TwitchKit
```
