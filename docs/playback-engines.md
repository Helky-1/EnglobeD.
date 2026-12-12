# Playback engines (Englobed / tvOS)

Lecture unifiée via **AetherEngine** (branding historique « Plozzigen ») and,
where still routed, native AVPlayer paths. LGPL obligations: [NOTICE.md](../NOTICE.md).

## Upstream 7.82.0 integration

Englobed consumes **upstream** `superuser404notfound/AetherEngine` **7.82.0**
through `Packages/AetherEngineFeatures` (SwiftPM trait `DolbyVisionFelCurves`
only). There is **no** brandomoore fork pin and **no** local fork corrections
(`PLOZZ_FRAME_ASS`, liveFastJoin bool, volume-gain engine hooks, etc.).

- Adapter: `Sources/EnginePlozzigen` → product `AetherEngineFeatures`
- Migration inventory: [engine-migration-7.82.md](engine-migration-7.82.md)
- Device checklist: [engine-migration-test-plan.md](engine-migration-test-plan.md)
- Compare regressions to tag `plozz-baseline`

Transitive media stack: FFmpegBuild **4.1.0** / FFmpeg **n9.1**, LibDovi
**2.2.0**. Signulous resigns each embedded `Aether*` framework.

## Englobed ASS note

Englobed does not vendor a local AetherEngine ASS frame patch; subtitle
rendering uses the stock upstream engine path (`preserveASSMarkup` + app-side
ASS overlay where applicable).

## Supported inputs (product target)

| Source | Input | Notes |
| --- | --- | --- |
| Stremio | HTTP(S) streams | infoHash / native torrent out of scope (greyed) |
| IPTV | Live M3U URLs (HLS, TS, …) | See [iptv-history.md](iptv-history.md) |
| Twitch | HLS (usher / GQL via TwitchKit) | Isolated replaceable module |

Out of scope: Plex/Jellyfin server transcode, Blu-ray/share discs, iOS PiP,
offline mobile downloads, music libraries.

## Overview

- **AetherEngine** — FFmpeg LGPL demux / software decode for formats AVPlayer
  does not cover well; dynamic `AetherLibav*` frameworks embedded in the IPA.
- **AVPlayer** — may remain on some simple HLS / MP4 routes via the inherited
  router; keep tvOS-only.

The playback router lives in FeaturePlayback / AppRuntime. Keep IPTV reliability
while Stremio HTTP and Twitch HLS share the same player session model.

## IPTV live

Durable lessons from the prototype:

- Distinguish M3U playlist, HLS redirects, and format probes.
- Cancel / serialize channel changes; never leave two connections overlapping.
- Typed, redacted diagnostics — no secrets in logs.
- Incident history: [live-tv-prototype.md](live-tv-prototype.md),
  [live-tv-reliability.md](live-tv-reliability.md).

## Audio / subtitles / AirPlay

- Tracks roadmap: [subtitle-audio-roadmap.md](subtitle-audio-roadmap.md).
- AirPlay / HomePod audio recovery (heritage):
  [airplay-audio-recovery.md](airplay-audio-recovery.md).

## Sideload

A Signulous-resigned IPA may lose Top Shelf App Groups; playback must not
depend on them. See [unsigned-ipa-signing.md](unsigned-ipa-signing.md).

## Verification

- Local or recorded HTTP / HLS fixtures.
- `python3 -I scripts/verify-static.py` then module `swift test` where relevant.
- On device: one Stremio HTTP title, one IPTV channel, one Twitch live — plus the
  [engine migration test plan](engine-migration-test-plan.md).
