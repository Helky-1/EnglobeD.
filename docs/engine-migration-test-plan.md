# AetherEngine 7.82.0 — device test plan

Run on a physical Apple TV (or tvOS simulator where noted) after the upstream
**7.82.0** integration. Compare failures against tag **`plozz-baseline`** (fork
build) on the same network and assets.

The fork previously carried fixes for **AAC timing**, **ASS durations**,
**remote HLS boundary**, and **byte-range segments**. Upstream 7.82.0 includes
its own fixes in those areas — still verify each row; do not assume parity.

Attach redact-safe logs only (no tokens, no full URLs with credentials). Prefer
`PlozzLog` / engine diagnostics already used in Englobed.

| # | Scenario | Steps | Expected result | Pass/Fail | Logs to attach |
| --- | --- | --- | --- | --- | --- |
| 1 | **Launch** | Cold-start Englobed on Apple TV; reach Home with focus on Play / primary rail | App launches without crash; Home usable before artwork finishes; no signing/App Group fatal | ☐ | Launch console from device; note tvOS version / IPA build |
| 2 | **IPTV** | Add or use an existing M3U; open Live TV; zap across ≥3 channels (HLS and/or TS if available) | First frame in reasonable time; channel changes cancel prior load; no dual-connection hang | ☐ | Live TV / engine load phase lines; channel URLs redacted |
| 3 | **H.264** | Play a VOD or live asset that is H.264 (progressive or HLS) | Stable video+audio; scrub works; no software-decode storm on a hardware-capable stream | ☐ | `sourceVideoCodecName`, backend, first-frame timing |
| 4 | **HEVC HDR10** | Play HEVC HDR10 title (file or HTTP) | HDR10 tone-mapping / display criteria applied; picture not crushed; audio OK | ☐ | `sourceVideoFormat`, display-criteria lines, any HDR refusal |
| 5 | **DoVi Profile 8** | Play Dolby Vision P8 (single-layer) asset | Plays as DV or documented fallback; FEL fold behaviour matches `foldsDolbyVisionFEL` policy; no crash | ☐ | DV enhancement / format probe; trait note (`DolbyVisionFelCurves` on) |
| 6 | **Subtitles** | Enable text (SRT/VTT) and ASS/SSA; also one bitmap (PGS) if available; seek across cues | Cues appear on time; ASS styling acceptable; no stuck overlay after seek | ☐ | Subtitle track select + cue timing; compare ASS duration vs `plozz-baseline` |
| 7 | **AAC seeks** | Play AAC-LC (and HE-AAC if available); scrub and skip ±30s repeatedly | A/V stay in sync after seeks; no growing audio drift (fork AAC timing regression check) | ☐ | Audio codec, seek completion, any demux error codes |
| 8 | **HLS** | Play remote multivariant HLS (VOD) and one live HLS playlist; exercise rendition switches if UI exposes them | Native remote HLS path stable; boundary between segments clean; custom query/auth still works | ☐ | `nativeRemoteHLS`, segment errors, playlist reload; compare HLS boundary vs baseline |
| 9 | **Sleep resume** | Start playback; send Apple TV to sleep (≥1 min); wake; resume or restart play | Playback recovers or fails with typed error — no wedged session / silent black frame | ☐ | Media-services reset / session-ready lines around sleep |
| 10 | **Custom headers** | Play HTTP(S) asset that requires custom headers (IPTV token header or Stremio-style header map) | Headers applied (`httpHeaders`); 401/403 surfaced as typed failure if wrong; success when correct | ☐ | Redacted header keys only; HTTP status / engine error |

## Pass criteria

- All 10 rows exercised on a sideloaded IPA built from this branch.
- Any fail includes: asset class, whether `plozz-baseline` passes on the same
  asset, and a short log excerpt.
- Top Shelf App Group loss under Signulous is **not** a playback fail (see
  `docs/gutting-report.md` RISQUE).

## Out of scope for this plan

- Dual-Layer Dolby Vision, TrueHD/DTS:X object-audio traits, `ewaLanczos`
- Native torrent / infoHash
- iOS / iPadOS
