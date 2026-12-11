# Twitch → Englobed — note de conception (phase 4B)

Intégration tvOS uniquement : OAuth device code, catalogue lives, lecture HLS
via `TwitchKit`, qualité / audio seul / chat lecture, protection pub + proxys.
Hors `MediaProvider` (pas de Home / Search Stremio-like). VODs, clips, multi-vue
et envoi de chat hors scope.

## 1. Lancer un live dans le lecteur existant

Réutiliser le **chemin live IPTV**, pas le lecteur VOD Home :

1. `TwitchService.resolvePlayback(login:adProtection:)` → `TwitchPlaybackOffer`
   (`masterURL`, `qualities`, `httpHeaders`, `delivery`).
2. `TwitchQualityPreference.pick(from:)` (réglage profil) → URL variante ou
   master (Auto).
3. Brancher `LiveChannelPlayerView` avec
   `LiveChannelInput.stream(url:headers:)` — même seam que
   `ProviderIPTV` / `LiveTVPlaybackPreparation` (`channel.httpHeaders` → moteur).
4. `makeEngine` = `PlozzigenVideoEngine` (composition `AppShell`), comme Live TV.
5. Tokens Twitch **jamais** dans les headers proxy ; seuls les headers d’offre
   (User-Agent / Origin community ou Usher) transitent.

Écran de résolution dédié (timeout global 12 s) avant montage du player :
messages d’étape (« Recherche d’un proxy… », retard ~32 s) puis erreur
actionnable (`TwitchError` → actions Réessayer / Usher direct / Réglages).

## 2. Qualité, audio seul, chat, overlay pub

Tous vivent dans le **chrome FeatureTwitch** autour de `LiveChannelPlayerView`,
pas dans le guide IPTV :

| Surface | Emplacement | Notes |
| --- | --- | --- |
| Qualité | Contrôles overlay focusables | Auto / Source / hauteurs de `offer.qualities` ; changement = nouvelle URL, bord live conservé |
| Audio seul | Même barre | Bascule `audio_only` ; vignette + titre + viewers ; retour restaure la qualité vidéo précédente |
| Chat | `TwitchChatOverlay` (~28 % largeur) | `TwitchChatClient` anonyme ; **non focusable** ; tampon ≤ 200 ; lots ; cycle de vie = session player |
| Anti-pub | `TwitchAdBlockOverlay` + mute | Mode `mute`/`delay` + Usher : `TwitchAdMonitor` ; plein écran + `isAudible=false` ; mode `delay` : bandeau « Retard ~32 s » ; mode `off` : pas de moniteur |

Préférences (qualité défaut, chat défaut, audio défaut, mode pub, proxy
personnalisé) : store **par profil** (`SettingsKey.scoped`), pas de
`UserDefaults` dans un `body`.

## 3. Cycle de vie session

```
idle → resolving (≤12s) → playing
         ↘ failed (actions)
playing → (qualité / audio) rebind URL
        → ad monitor on/off selon mode + delivery
        → chat connect/disconnect avec le player
        → stream ended / offline → catalogue + message
        → network blip → reconnexion bornée (politique live existante si exposée)
any → dismiss / erreur → cancel resolve+monitor+chat, restore volume, drop offer
```

Annulation garantie si le lecteur se ferme pendant la résolution (génération
UUID + `Task.cancel` dans le modèle Observable `@MainActor`).

## 4. Écarts assumés

- Twitch **hors** `MediaProvider` / registre Home ; onglet shell minimal
  (structure 4 onglets finalisée en phase 5).
- Pas de multi-vue, VOD, clips, envoi IRC, notifications.
- Qualité mémorisée par profil via store Twitch dédié (pas extension de
  `PlaybackSettings` IPTV/VOD).
- Reconnexion réseau : réutilise `LiveChannelPlayerView` / engine si déjà
  présente ; pas de second path parallèle.
- Proxys community = tiers (note réglages) ; GQL/Usher hors CGU Twitch — module
  `TwitchKit` isolé et remplaçable.
- Focus Apple TV et headers→moteur : non vérifiés sans build tvOS.
