# Agent guidance — Englobed

Englobed is a tvOS-only Apple TV app (Stremio + IPTV + Twitch), forked from
Plozz (GPL-3.0) and distributed by sideload (unsigned IPA from Codemagic,
signed with Signulous). Contributors own understanding, review, and validation
of every change. An agent's confidence is not a substitute for evidence.

These instructions apply across the repository. Keep machine-specific
configuration and credentials out of committed guidance. Prefer
[CLAUDE.md](CLAUDE.md) and [`.cursor/rules/`](.cursor/rules/) for the
Englobed product scope; link to existing docs instead of duplicating them.

## Scope

- **In:** tvOS UI and focus, Stremio (account + addons, HTTP streams; infoHash
  greyed out), IPTV (M3U + XMLTV), Twitch (device-code OAuth, HLS via an
  isolated replaceable GQL/usher module, IRC chat, quality, audio-only).
- **Out:** iOS/iPadOS, Plex/Jellyfin/Emby/Silo servers, network shares, music
  libraries, downloads managers, trackers (Trakt, Simkl, AniList, MAL,
  Last.fm), Seerr, native torrent playback, TestFlight/App Store/fastlane
  delivery paths, and any new "supported source" inventory beyond Stremio /
  IPTV / Twitch.
- Do not expand the product surface unless the prompt explicitly asks for it.
  Execute one requested prompt at a time, then stop and summarize.

## Understand the change

- Read the relevant code and module README before editing. Check the working
  tree and preserve unrelated or uncommitted work.
- For Live TV / IPTV changes, consult the [IPTV history](docs/iptv-history.md)
  for historical context, not a specification.
- Keep changes focused on the requested behavior. Reuse existing helpers,
  ownership boundaries, naming, and error handling instead of creating a
  parallel implementation. A page or rail that loads content after its header
  follows the [page loading scaffold](docs/page-loading-scaffold.md) rather than
  growing another fetch/placeholder path.
- Put shared behavior in the appropriate `Feature*Core`, core, or runtime
  module; keep the app shells thin.
- Preserve profile, account, and parental-authorization boundaries, including
  after asynchronous work. Reuse existing settings models and profile-scoped
  stores for preferences.
- Target **tvOS only**. Do not add or revive iOS/iPadOS code paths, availability
  gates, or UI variants.
- Follow existing native controls, **focus** behavior, accessibility, and
  reduced-effects fallbacks. Finalize UI behavior and source copy with the
  maintainer before starting translation work.

## Hero and navigation continuity

- Home and detail share one transparent-wordmark reveal: resolved logo plus a
  short crossfade. Home's Play/Watchlist row must remain usable immediately; do
  not gate the whole foreground on artwork.
- A Home hero slide that is already loaded must not fade or dim when the slide
  changes or when the page is pulled. First-load fades belong to the detail
  stage only.
- Reserve the slot for every asynchronously resolved hero action (for example
  the trailer button) from the first frame so Play does not move when it lands.
- Seed the detail stage only with landscape artwork. A portrait poster
  stretched into the landscape hero and then replaced by the backdrop reads as
  resizing.
- Scope shell navigation requests to the stack that owns them. Other tabs
  must keep their pushed pages and scroll positions.
- Keep these invariants covered by hosted/rendered tests; see
  [SwiftUI guidelines](docs/swiftui-guidelines.md#hero-continuity) and
  [page loading scaffold](docs/page-loading-scaffold.md#hero-stages).

For state ownership, cancellation, lifecycle adapters, and deterministic tests,
follow [state management](docs/state-management.md). Language, view, fixture,
and comment conventions live in the
[Swift/SwiftUI guidelines](docs/swiftui-guidelines.md); do not duplicate those
rules here.

## Build and verify

Use `tools/generate-project.sh`, not bare XcodeGen. `project.yml` and
`Package.swift` are the source of truth; do not commit the generated Xcode
project. Prefer module-level `swift test --package-path …` checks when a full
tvOS simulator build is unavailable.

Select the smallest checks that cover the actual risk using
[the testing policy](docs/testing-policy.md). Add regression coverage for
changed behavior and expand coverage when the evidence requires it. Do not
describe a focused run, skipped test, or missing result as a full pass.

For observing real behaviour on a simulator or a physical Apple TV — log
capture, frame recording, in-app presentation diagnostics, and which paths need
a human — follow [agent device debugging](docs/agent-device-debugging.md).
Transient states are gated on data, never on timers.

For performance work, measure the real workload before and after under
comparable conditions. Explain CPU, memory, I/O, and cancellation tradeoffs; a
benchmark must complete its intended work to count. Use the
[performance lab](docs/performance-lab.md) and
[debugging guide](docs/performance-debugging.md), not timing guesses or
unbounded background probes.

For localization, follow [source-string rules](docs/localization.md) and the
[reviewed translation pipeline](docs/translations.md). Do not hand-edit the
string catalog, skip independent translation review, or advance the source
snapshot before the required checks finish.

## Protect users and other work

- Keep secrets out of code, commits, logs, fixtures, and screenshots. Use the
  existing Keychain storage and secret-safe logging conventions.
- Surface errors through the existing typed errors, logging, and UI paths.
  Cancellation is not success; do not hide failures behind success-shaped
  defaults.
- Bound temporary servers, simulators, and profiling runs. Track resources you
  start and stop only those you own.
- Do not work around a blocked build by deleting unrelated outputs, purging
  shared developer caches, or resetting shared services.
- A code change does not authorize device installation, credential/signing
  changes, merging, or distribution. Obtain explicit authorization for those
  actions. Sideload delivery (Codemagic IPA + Signulous) is outside default
  agent authority.

## Legal and provenance

- Preserve `LICENSE`, `NOTICE.md`, `LICENSE-EXCEPTION.md`, and Plozz copyright
  notices. Published Englobed code remains under GPL-3.0 (plus the existing
  exception file). See [`.cursor/rules/englobed-legal.mdc`](.cursor/rules/englobed-legal.mdc).

## Hand off clearly

Explain the behavior changed, relevant tradeoffs, checks actually run, and
remaining limitations. Distinguish simulator evidence from physical-device
results, and a suspected cause from a demonstrated fix.

At the end of each prompt, report: (1) files modified, (2) tests run and
expected result, (3) what was not verified for lack of a tvOS build, (4)
remaining risks. Then stop.

Keep detailed procedures in their existing documents and link to them here
instead of duplicating them.
