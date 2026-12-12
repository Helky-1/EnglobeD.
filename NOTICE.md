# Origine du projet

**Englobed** est dérivé de **Plozz**
([github.com/brandomoore/Plozz](https://github.com/brandomoore/Plozz)),
Copyright (c) 2026 Brandon Moore, publié sous la **GNU GPL-3.0** (voir
[`LICENSE`](LICENSE) et [`LICENSE-EXCEPTION.md`](LICENSE-EXCEPTION.md)).

Modifications majeures prévues pour Englobed (migration en cours) :

- retrait des cibles et chemins **iOS / iPadOS** ;
- retrait des serveurs média (Plex, Jellyfin, Emby, Silo), partages réseau,
  musique, trackers et Seerr ;
- ajout de **Stremio** (compte, addons, flux HTTP) et **Twitch** (OAuth device
  code, HLS, chat) ;
- distribution **sideload** (IPA non signée / Signulous), hors App Store.

Les mentions de copyright et d’attribution Plozz / contributeurs d’origine
restent. Le reste de ce fichier documente les obligations LGPL liées au moteur
de lecture hérité.

---

# LGPL Compliance — FFmpeg (via AetherEngine / FFmpegBuild)

Englobed's on-device decode engine, **Plozzigen** (the app's branding of the
**AetherEngine** media engine), uses **FFmpeg** to demux and software-decode the
formats `AVPlayer` can't. Englobed does **not** build FFmpeg itself — it is pulled
in transitively, as prebuilt xcframeworks, by upstream AetherEngine via the
**FFmpegBuild** Swift package. This documents FFmpeg's licensing and the LGPL
obligations Englobed must meet to ship it.

## TL;DR

The bundled FFmpeg is an **LGPL-2.1-or-later media-library** build — no `--enable-gpl` (so
no GPL-only codecs such as x264/x265) and nothing "nonfree/unredistributable".
FFmpeg's `libav*` libraries ship as xcframeworks embedded in the app bundle as
frameworks (`AetherLibavcodec.framework`, `AetherLibavformat.framework`,
`AetherLibavutil.framework`, `AetherLibswscale.framework`,
`AetherLibavfilter.framework`, `AetherLibswresample.framework`, …). Englobed
distributes by **sideload** (Codemagic unsigned IPA → Signulous resign); Signulous
must resign **each** embedded framework. The upstream AetherEngine Apple App Store
exception is **irrelevant** for this sideload path — Englobed still owes the LGPL
relink / source-offer / attribution duties below for the embedded FFmpeg libraries.

## What ships, and where it comes from

| Component | Source (pinned) | License |
|---|---|---|
| AetherEngine (media engine; "Plozzigen") | `github.com/superuser404notfound/AetherEngine` **7.82.0** (`422784f7f1309129537f307decddb29acb093062`) via local `Packages/AetherEngineFeatures` (trait `DolbyVisionFelCurves`) | LGPL-3.0 (upstream also offers an App Store exception — unused for Englobed sideload) |
| FFmpeg `libav*` (demux / decode / audio bridge / HLS-fMP4 mux) | `github.com/superuser404notfound/FFmpegBuild` `4.1.0` (FFmpeg **n9.1**) | **LGPL-2.1-or-later** |
| dav1d 1.5.5 (AV1 software decoder, separate xcframework) | bundled by FFmpegBuild | BSD-2-Clause (permissive) |
| zimg 3.0.6 (image scaling and color conversion) | bundled by FFmpegBuild | WTFPL |
| libzvbi 0.2.46 (teletext decoder) | bundled by FFmpegBuild; GPL sources excluded by its build recipe | LGPL-2.0-or-later, conveyed under LGPL-2.1; `ure.c` MIT |
| libdovi (Dolby Vision RPU parser) | `github.com/superuser404notfound/LibDovi` `2.2.0` | MIT |

Englobed's root `Package.swift` declares **`AetherEngineFeatures`** for this stack
(not a direct AetherEngine URL). FFmpegBuild and LibDovi remain transitive
dependencies (AetherEngine owns their version alignment). Concrete pins live in
the committed root `Package.resolved`. `tools/generate-project.sh` copies that
canonical lock into the generated Xcode workspace
`Package.resolved`.

## Engine linkage and LibTrueHD

Upstream AetherEngine exports the engine dynamically so the decoder runtime stays
separate from Englobed's Objective-C/C++ unwind table. The app embeds and Signulous
resigns `AetherEngine.framework`; FFmpeg remains in separate dynamic
`AetherLibav*` frameworks (enforced by `scripts/make-ipa.sh` post-archive checks).

Englobed enables only the `DolbyVisionFelCurves` package trait. The
`TrueHDObjectAudio` and `DTSXObjectAudio` traits stay off; object-audio height
renderers are not linked for product playback. Ordinary channel-audio decoding
remains available through FFmpeg. Retained in-app LibTrueHD notice files (if still
bundled) are historical attribution only and do not imply height-channel
conversion is available.

## FFmpeg license facts

Upstream FFmpeg `libav*` via FFmpegBuild **4.1.0** (FFmpeg **n9.1**) are
**LGPL-2.1-or-later**. The build enables neither `--enable-gpl` nor
`--enable-version3`; the exact component licenses and notices live in the
release's `LICENSES/` directory. The build is scoped to demux, decode, selected
filters and the AVPlayer bridge. It includes FLAC and E-AC-3 encoders and
MP4/MOV/HLS muxers for that bridge, plus AAC-LC and ALAC encoders for silent
tails when audio ends before video. It ships **no CLI binaries, no
network/protocol stack, and no GPL or nonfree components** — so there is no
GPL/nonfree taint to redistribution.

## LGPL obligations (what Englobed must satisfy to ship)

The bundled LGPL libraries impose **relink**, **source-offer**, and
**attribution** duties:

1. **Dynamic-link / relink ability.** FFmpeg is distributed as xcframeworks
   embedded in the app bundle as frameworks (see the `Copy *.framework` /
   Signulous resign steps), and the complete corresponding source + public build
   recipe (below) together let a user relink against a modified FFmpeg.
2. **Source offer.** Publish, or offer in writing, the complete corresponding
   source for the exact FFmpeg version shipped. FFmpegBuild **4.1.0** pins
   FFmpeg **n9.1** and its build script (`build.sh`) is public at
   `github.com/superuser404notfound/FFmpegBuild`, so the corresponding source is
   fully reproducible from a pinned upstream.
3. **Attribution + license texts.** The shared in-app **Attributions** data
   (`Sources/CoreModels/PlozzAttributions.swift`) is displayed from tvOS Settings
   and credits FFmpeg, libdovi and the other dependencies. Ship FFmpeg's
   LGPL-2.1 license text (and any bundled dependency notices) there and/or in a
   `THIRD_PARTY_LICENSES` file in the bundle.
4. **No GPL/nonfree creep.** Keep the FFmpeg build limited to its LGPL
   components: never adopt a `--enable-gpl` / `--enable-nonfree` FFmpeg (no
   x264/x265, etc.). This is owned by the FFmpegBuild package, so pin a
   compatible LGPL release.

The in-app list also identifies the pinned Swift packages, current service
integrations and bundled font families. Standard-library metadata tests in
`tools/tests/test_ci_pipeline.py` compare every package source reference with
`Package.resolved` and check metadata-service and font coverage. These checks do
not resolve packages or build the app.

## Verifying the shipped license

FFmpeg compiles its license flags into each framework's `config.h`. To confirm a
build is clean LGPL (no GPL, no nonfree):

```bash
# In the built FFmpeg framework (SwiftPM checkout / DerivedData artifact):
grep -E 'define (FFMPEG_LICENSE|CONFIG_NONFREE|CONFIG_GPL|CONFIG_VERSION3) ' <path>/config.h
# Expect: FFMPEG_LICENSE "LGPL version 2.1 or later", CONFIG_NONFREE 0, CONFIG_GPL 0, CONFIG_VERSION3 0
```

Authoritative build details (FFmpeg version, configure flags, dependency
provenance) live in the FFmpegBuild repository, which produces the binaries.

---

# Twitch (TwitchKit)

Le module `Packages/TwitchKit` (auth Device Flow, Helix, résolution HLS via
proxys community / Usher / VOD delay, chat IRC lecture seule) est porté depuis
l’ancien dépôt **[Helky-1/Englobed](https://github.com/Helky-1/Englobed)**
(`Packages/TwitchKit`), publié sous **GNU Affero General Public License v3.0
(AGPL-3.0)**.

Cet ancien Englobed s’appuie sur des idées / motifs issus de forks communautaires
autour de **aiostreams-ios** (proxys playlist HLS, paramètres Usher / GQL
playback). Les en-têtes de copyright/licence présents dans les fichiers repris
sont conservés. Englobed (ce dépôt) reste sous **GPL-3.0** pour le code publié ;
lors d’une redistribution qui inclut TwitchKit tel que porté depuis la
référence AGPL, respecter les obligations de la licence d’origine de cette
brique (AGPL-3.0) en plus de la GPL-3.0 du projet.
