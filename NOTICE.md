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
in transitively, as prebuilt xcframeworks, by AetherEngine via the
**FFmpegBuild** Swift package. This documents FFmpeg's licensing and the LGPL
obligations Englobed must meet to ship it.

## TL;DR

The bundled FFmpeg is an **LGPL-2.1-or-later media-library** build — no `--enable-gpl` (so
no GPL-only codecs such as x264/x265) and nothing "nonfree/unredistributable".
It is App-Store-redistributable, subject to the LGPL relink / source-offer /
attribution duties below. FFmpeg's `libav*` libraries ship as xcframeworks
embedded in the app bundle as frameworks (`AetherLibavcodec.framework`,
`AetherLibavformat.framework`, `AetherLibavutil.framework`, `AetherLibswscale.framework`,
`AetherLibavfilter.framework`, `AetherLibswresample.framework`, …).

## What ships, and where it comes from

| Component | Source (pinned) | License |
|---|---|---|
| AetherEngine (media engine; "Plozzigen") | `github.com/brandomoore/AetherEngine` @ `83952cfc9c29a3ef4812a290e46f81526cb986bc` | LGPL-3.0 with Apple Store exception |
| FFmpeg `libav*` (demux / decode / audio bridge / HLS-fMP4 mux) | `github.com/superuser404notfound/FFmpegBuild` @ `3.19.3` (FFmpeg **n8.1.3**) | **LGPL-2.1-or-later** |
| dav1d 1.5.5 (AV1 software decoder, separate xcframework) | bundled by FFmpegBuild | BSD-2-Clause (permissive) |
| zimg 3.0.6 (image scaling and color conversion) | bundled by FFmpegBuild | WTFPL |
| libzvbi 0.2.46 (teletext decoder) | bundled by FFmpegBuild; GPL sources excluded by its build recipe | LGPL-2.0-or-later, conveyed under LGPL-2.1; `ure.c` MIT |
| libdovi (Dolby Vision RPU parser) | `github.com/superuser404notfound/LibDovi` @ `2.2.0` | MIT |

Englobed's own `Package.swift` declares **only** AetherEngine for this stack;
FFmpegBuild and LibDovi are its transitive dependencies (AetherEngine owns their version
alignment). The concrete pins live in the committed root `Package.resolved`.
`tools/generate-project.sh` copies that canonical lock into generated Xcode
projects at
`Plozz.xcodeproj/project.xcworkspace/xcshareddata/swiftpm/Package.resolved`.

## Engine linkage and LibTrueHD

The pinned fork exports AetherEngine dynamically to separate its decoder
runtime from Englobed's Objective-C/C++ unwind table. Both apps embed and sign
`AetherEngine.framework`; FFmpeg remains in separate dynamic frameworks.

[LibTrueHD 3.1.0](https://github.com/superuser404notfound/LibTrueHD/tree/3.1.0)
was linked in earlier builds. Englobed now disables the `TrueHDObjectAudio` and
`DTSXObjectAudio` package traits; LibTrueHD is no longer resolved or linked.
Ordinary channel-audio decoding remains available through FFmpeg. LibTrueHD's C API and
Apple packaging are MIT, copyright Quick104 and Vincent Herbst; the compiled
truehd and oamd crates are Apache-2.0, copyright Rainbaby and contributors.
Both apps ship its unmodified `LICENSE`, `LICENSE-APACHE` and `NOTICE` as
`LibTrueHDLicense.txt`, `LibTrueHDApacheLicense.txt` and `LibTrueHDNotices.txt`.
The shared acknowledgements page retains the library's credit and exact source
tag, explicitly identifying it as no longer linked. These retained notices do
not imply that height-channel conversion remains available.

## FFmpeg license facts

Upstream FFmpeg `libav*` and FFmpegBuild 3.19.3 are **LGPL-2.1-or-later**.
The build enables neither `--enable-gpl` nor `--enable-version3`; the exact
component licenses and notices live in the release's `LICENSES/` directory.
The build is scoped to demux, decode, selected filters and the AVPlayer bridge.
It includes FLAC and E-AC-3 encoders and MP4/MOV/HLS muxers for that bridge,
plus AAC-LC and ALAC encoders for silent tails when audio ends before video.
It ships **no CLI binaries, no network/protocol stack, and no GPL
or nonfree components** — so there is no GPL/nonfree taint to redistribution.

## LGPL obligations (what Englobed must satisfy to ship)

The bundled LGPL libraries impose **relink**, **source-offer**, and
**attribution** duties:

1. **Dynamic-link / relink ability.** FFmpeg is distributed as xcframeworks
   embedded in the app bundle as frameworks (see the `Copy *.framework` /
   `Signing *.framework` build steps), and the complete corresponding source +
   public build recipe (below) together let a user relink the app against a
   modified FFmpeg. *(Before an App Store submission, confirm the embedded
   frameworks are the relink-eligible artifacts for that release.)*
2. **Source offer.** Publish, or offer in writing, the complete corresponding
   source for the exact FFmpeg version shipped. FFmpegBuild pins FFmpeg
   **n8.1.x** and its build script (`build.sh`) is public at
   `github.com/superuser404notfound/FFmpegBuild`, so the corresponding source is
   fully reproducible from a pinned upstream.
3. **Attribution + license texts.** The shared in-app **Attributions** data
   (`Sources/CoreModels/PlozzAttributions.swift`) is displayed by both the tvOS
   and iOS/iPadOS settings screens and credits FFmpeg, libdovi and the other
   dependencies. Ship FFmpeg's
   LGPL-2.1 license text (and any bundled dependency notices) there and/or in a
   `THIRD_PARTY_LICENSES` file in the bundle.
4. **No GPL/nonfree creep.** Keep the FFmpeg build limited to its LGPL components: never adopt a
   `--enable-gpl` / `--enable-nonfree` FFmpeg (no x264/x265, etc.). This is owned
   by the FFmpegBuild package, so pin a compatible LGPL release.

The in-app list also identifies the pinned Swift packages, current service
integrations and bundled font families. Standard-library metadata tests in
`tools/tests/test_ci_pipeline.py` compare every package source reference with
`Package.resolved` and check metadata-service and font coverage. These checks do
not resolve packages or build either app.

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
