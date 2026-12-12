# AetherEngine migration — upstream 7.82.0

Englobed left the `brandomoore/AetherEngine` fork and consumes upstream
**`superuser404notfound/AetherEngine` exact 7.82.0** through the local wrapper
package `Packages/AetherEngineFeatures`.

## Integration shape

| Layer | Role |
| --- | --- |
| `Packages/AetherEngineFeatures` | Pins upstream 7.82.0 with SwiftPM trait `DolbyVisionFelCurves`; product re-exports `AetherEngine` |
| Root `Package.swift` | Depends on product `AetherEngineFeatures` (not the fork URL) |
| `EnginePlozzigen` | Sole adapter (`PlozzigenVideoEngine`, probes, scrub, ASS overlay) |
| `FeaturePlayback` | Engine-agnostic chrome; no direct `import AetherEngine` |

**XcodeGen cannot express SwiftPM traits.** Trait selection therefore lives only
in `AetherEngineFeatures/Package.swift`. Do not reintroduce `traits:` on the
root package or in `project.yml`.

Transitive pins (from committed `Package.resolved` after the migration):

| Component | Pin |
| --- | --- |
| AetherEngine | **7.82.0** |
| FFmpegBuild | **4.1.0** (FFmpeg **n9.1**) |
| LibDovi | **2.2.0** |

Compare behaviour against git tag **`plozz-baseline`** (pre-migration tip).

## Compatibility verification (7.78.0 → 7.82.0)

Reconfirmed against local clones under gitignored `reference/`
(`git ls-remote --tags` → latest published tag is **7.82.0**, 2026-12-11;
`AetherEngine+Version.swift` → `AetherEngine.version == "7.82.0"`).

Public API removals/changes (`git diff -U0 7.78.0 7.82.0 -- Sources |
grep -E '^-\s*(public|open)'`):

| Symbole | Statut 7.82.0 | Utilisé par Englobed ? | Action |
| --- | --- | --- | --- |
| `AetherEngine.version` (`"7.78.0"` → `"7.82.0"`) | identique (valeur) | oui (`PlozzigenVideoEngine.displayName`, tests) | aucune (API stable) |
| `setFillPictureArea(_:animated:)` | changé → `(_:scaling:animated:)` (`.cover` défaut) | non | aucune |
| `PictureFillGeometry.planeRect` / `changesPicture` | changé (+ `scaling`) | non | aucune |
| `HLSLiveIngestReader.init(language:)` | changé → `(language:trackID:)` | non (pas d’init host) | aucune |
| `HLSLiveIngestReader` conformance | élargi (`FragmentedSegmentBoundarySource`) | non (type non référencé) | aucune |
| Disc `openHTTPDiscImage(... selectPlaylist:)` | élargi (paramètre ajouté) | non | aucune |

**Verdict :** aucune adaptation d’appel Swift requise. Les champs live
`LoadOptions` utilisés (`isLive`, `dvrWindowSeconds`, `liveJoinProfile`,
`liveEdgeCushionSeconds`, `nativeRemoteHLS`, `httpHeaders`,
`displayCriteriaOwner`, …) restent publics et inchangés en signature.

### Bornes live (EngineBounds)

Pas de `LiveStability.swift` / `EngineBounds` locaux dans Englobed. Vérifié
dans amont 7.82.0 (`HLSVideoEngine.swift`, `VideoSegmentProvider.swift`,
`PlayerState.swift`) — **identiques à 7.78.0** :

| Borne | Valeur |
| --- | --- |
| Coupe `LiveJoinProfile.fastZap` | **0,5 s** |
| Coupe `LiveJoinProfile.standard` | **4,0 s** |
| Holdback playlist | **`3 × TARGETDURATION`** (≥ 18 s quand TD ≥ 6) |
| Coussin bord max | **45 s** (`maximumEdgeCushionSeconds`) |

### Changements de comportement par défaut (7.79 → 7.82) — sans compensation

Nouveautés **non activées** (opt-in) : `ewaLanczos`, `hdr10PlusHandling`
(reste `.keep`), `fillPictureArea` scaling `.fit`, `deinterlaceDecomb`,
traits object-audio / dual-layer.

Comportements moteur qui changent **sans option** et qui touchent Englobed :

| Zone | Changement | Proposition (non appliquée) |
| --- | --- | --- |
| Upscale auto 720p | Lanczos-3 (plus SR+MetalFX) | Observer VOD 720p ; garder `.automatic` |
| Live HLS ingest | Retry outage lien **28 s** (après 1er segment) vs 12 s | Tester zapping / Wi-Fi bursty IPTV+Twitch |
| Live MPEG-TS open | Probe plus court / format `mpegts` explicite | Vérifier zapping IPTV TS |
| Live HLS ingest + plafond `maxConcurrentSourceRequests` | Plafond plein → timeout ~70 s (avant : dépassement après 10 s) | Englobed n’impose pas ce plafond aujourd’hui |
| Stall VOD loopback | Hold jusqu’à ~30 s pendant attente producteur | Reprise VOD HTTP |
| FFmpeg **n9.1** (via FFmpegBuild 4.1.x) | Nouveaux majeurs lavc/lavf ; RPU / fMP4 / priming AAC | Checklist device (DV P8, AAC, fMP4) |
| Sous-titres ASS stéréo 3D | Dédoublonnage conserve les deux `\pos` | Rare ; smoke ASS |
| Audio shaping / Atmos (nuit, dialogue) | Conserve hauteurs quand `objectAudioRendering` on | Englobed force `.off` → neutre |

`liveJoinProfile` défaut amont reste `.fastZap` (inchangé 7.78 → 7.82) ;
Englobed le fixe explicitement (`.fastZap` / `.standard`).

### Dépendances transitives attendues (sans nouveau `Package.resolved`)

Résolution amont 7.82.0 / `Package.resolved` amont : **FFmpegBuild 4.1.x**
(n9.1), **LibDovi 2.2.0**, **SMBClient 0.3.x**, **LibTrueHD 3.2.1**
(présent dans le graphe SPM ; **non lié** sans trait `TrueHDObjectAudio` —
Englobed n’active que `DolbyVisionFelCurves`). Pas de package
`AetherEngineHeights` dans ce dépôt.

## Symbol inventory (EnginePlozzigen vs reference 7.82.0 tree)

Inventory method: collect `options.*` / `engine.*` member uses under
`Sources/EnginePlozzigen`, then grep `public var|let|func` declarations under
`reference/AetherEngine-7.82.0/Sources` (local clone; gitignored as
`reference/`).

### `LoadOptions` / player options — identical in 7.82.0

Evidence: declarations in upstream `Sources/AetherEngine/PlayerState.swift`
(and a few helpers under `AetherEngine+Subtitles.swift` / `aetherctl`).

`autoplay`, `declaredDurationSeconds`, `displayCriteriaOwner`,
`dolbyVisionHandling`, `dvrWindowSeconds`, `eagerNativeSubtitleReaders`,
`foldsDolbyVisionFEL`, `forwardBufferSegments`,
`generatesBackgroundScrubPreviews`, `httpHeaders`, `liveJoinProfile`,
`matchContentEnabled`, `maxAnalyzeDuration`, `maxConcurrentSourceRequests`,
`nativeRemoteHLS`, `objectAudioRendering`, `preferDualLayerDolbyVision`,
`preferredAudioLanguages`, `preferredSubtitleLanguages`,
`prepareNativeSubtitles`, `preserveASSMarkup`, `probesize`,
`progressiveSegmentDelivery`, `readsContainerAttachmentsAtOpen`,
`sequentialOrigin`, `sessionCacheByteBudget`, `softwareDVRRetention`,
`suppressDisplayCriteria`, `upscaleScaler`, `upscalesFullHDVideo`,
`upscalesLowResolutionVideo`.

Notes:

- Live fast-join now uses **`liveJoinProfile`** (e.g. `.fastZap`), not fork
  `liveFastJoin`.
- `preferDualLayerDolbyVision` remains **forced false** in the adapter;
  enabling Dual-Layer DV is a future option (trait / product decision).

### Engine members — mostly identical

~68 `engine.*` call sites resolve to public upstream API (`load`, `play`,
`pause`, `seek`, track selection, live DVR helpers, `liveScrubThumbnail`,
`sourceVideoFormat`, volume, taps, …).

**Notes post-vérification**

| Symbole | Classification | Notes |
| --- | --- | --- |
| Stage string `"engine.fullProbeRetry"` | app-only (diagnostics) | Ce n’est **pas** un appel API amont ; le retry refait `engine.load` avec probe non borné |
| Fork volume-gain surface (`setVideoVolumeGain`, `nativeAudioOnlyPlayer`, …) | removed from app | See fork features below |

### Types still used (identical)

`AetherEngine` (module + type alias), `AetherPlayerView`, `AetherEngineError`,
`AetherRunFacts`, `FrameExtractor` / `makeFrameExtractor`, `EngineLog`,
`MediaSource`, `probe`.

`FeaturePlayback` talks only to `VideoEngine` — no direct Aether symbols.

Version display: `PlozzigenVideoEngine.displayName` lit
`AetherEngine.version` (pas de constante dupliquée côté lecteur).

## Removed fork features (must not return)

These existed on the brandomoore fork / local patches and are **not** public
upstream 7.82.0 API. Adapter commits removed call sites; comments may still
name them for archaeology.

| Fork feature | Former use | Upstream status |
| --- | --- | --- |
| Volume Boost / spatial gain engine hooks | `nativeAudioOnlyPlayer`, `preparesNativeHLSVolumeGain`, `setVideoVolumeGain`, surround gain | **Absent** — UI “Volume Boost” copy may remain in `FeaturePlayback` as product UX, without fork engine APIs |
| `nativeAudioOnlyPlayer` | Radio / audio-only native player path | **Absent** |
| `FrameASS` / `PLOZZ_FRAME_ASS` | Local ASS frame patch | Removed in phase 1.6; still **absent** upstream |
| `promotionWindowSeconds` | Nested on fork `softwareDVRRetention` | **Absent** — promotion intent kept in app state only |
| `preparesNativeHLSVolumeGain` | Prefetch gain for native HLS | **Absent** |
| `liveFastJoin` | Bool fast-join | **Absent** — replaced by `liveJoinProfile` |
| `prefersDirectLiveH264` | TS live H.264 shortcut | **Absent** |
| `limitsUpscalingTo720p` | Cap upscaler | **Absent** — use `upscales*` / `upscaleScaler` only |

## Future options NOT enabled

Present in upstream 7.82.0 but **not** turned on for Englobed:

| Option / trait | Why off |
| --- | --- |
| `ewaLanczos` upscale scaler | Not selected; stick to `.automatic` / `.lineArt` |
| `hdr10PlusHandling` policy changes | Keep current probe + display-criteria behaviour |
| `DualLayerDolbyVision` trait / `preferDualLayerDolbyVision = true` | Adapter forces false; dual-layer path unvalidated on Apple TV sideload |
| `TrueHDObjectAudio` / `DTSXObjectAudio` traits | Object-audio height renderers not enabled; bed decode via FFmpeg remains |
| Other optional engine traits | Only `DolbyVisionFelCurves` is enabled in the wrapper |

## LGPL / resign

Embedded `AetherLibav*.framework` (and related) ship as dynamic frameworks.
Signulous must resign **each** embedded framework — see `scripts/make-ipa.sh`
post-archive checks and `NOTICE.md`.

## Related docs

- Test checklist: [`engine-migration-test-plan.md`](engine-migration-test-plan.md)
- Playback overview: [`playback-engines.md`](playback-engines.md)
- Baseline / coupling: [`gutting-report.md`](gutting-report.md)
