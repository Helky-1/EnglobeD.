# Englobed — glossaire Home / navigation

Home regroupe le contenu disponible pour un profil, sans changer les règles
d’accès des sources sous-jacentes (Stremio, IPTV, Twitch).

## Language

**Home section**:
A configurable part of Home, such as Continue Watching, Live TV, or the Hero.
Its content is independent of its visual layout.
_Avoid_: Widget, module

**Home row**:
A horizontal group of cards, such as Continue Watching or a catalog row. Home's
movable content is presented as rows; Hero and Showcase belong to the page
layout.

**Collection**:
A named group of titles. A Home section can use a collection without changing
the collection itself.

**Section layout**:
The visual presentation of a section's content, such as posters, landscape
cards, or Featured cards.

**Hero**:
The optional featured area anchored at the top of Home. Its content and
appearance are configurable, but its position is not.

**Ratings**:
Scores from critics or audiences, such as a TMDB or IMDb-style rating for a
title. An age rating such as PG-13 describes suitability, not how well a title
was received.

**Showcase**:
The Apple TV layout whose preview follows the focused card. The preview belongs
to the page layout rather than to a movable section.

**Row preset**:
A starting arrangement of Home rows, independent of the page layout and card
labels.

**Channel shortcut**:
A Home card that opens a live channel. It is not a resumable movie or episode.

**Refresh surface**:
The topmost visible page that may ask its provider for fresher data after the
app or a page becomes visible again. Only the surface receives the request.

**Refresh profile**:
The tvOS timing and action policy used by the content refresh coordinator.
Platform policy lives here, not in view bodies.

**Watch-state refresh**:
A movie/episode-page return refresh that updates played/progress state only. It
does not reload children, change seasons, or navigate.

## Englobed sources

**Addon Stremio**:
Extension Stremio (manifest + ressources) qui expose catalogues, métadonnées
et/ou flux. L’utilisateur installe ses propres addons ; Englobed n’en fournit
pas.

**Catalogue**:
Liste ou grille de titres servie par un addon Stremio (type, id, page). Une
Home row peut présenter un catalogue sans en modifier la source.

**Flux (stream)**:
URL ou descripteur de lecture proposé pour un titre. Englobed lit les flux
**HTTP** ; les entrées infoHash / torrent natif restent hors scope (grisées).

**Compte Stremio**:
Identité Stremio de l’utilisateur (addons, bibliothèque, Continuer). Distinct
du profil local Englobed.

**Chaîne IPTV**:
Entrée live issue d’une playlist (nom, URL, groupe, logo, id EPG éventuel).

**Playlist**:
Source M3U (locale ou URL) qui définit les chaînes IPTV. Le guide programme
associe les chaînes via **XMLTV** / EPG.

**Live Twitch**:
Diffusion en cours d’une chaîne Twitch, lue en HLS après auth device code.
Qualité et mode audio seul s’appliquent à ce live.

**Catégorie Twitch**:
Jeu ou catégorie Twitch servant de filtre / navigation (browse), distincte
d’une chaîne ou d’un live précis.
