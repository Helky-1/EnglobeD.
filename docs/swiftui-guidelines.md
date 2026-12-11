# Swift and SwiftUI guidelines (Englobed / tvOS)

Source of truth for toolchain and deployment: `Package.swift`, `project.yml`,
and CI. Englobed targets **tvOS only**.

## Repository layout

```text
App/                      tvOS app shell (legacy Plozz name may remain during migration)
Sources/CoreModels/       domain models, policies, protocols
Sources/CoreNetworking/   HTTP, endpoints, secret-safe logging
Sources/CoreUI/           shared presentation and environment keys
Sources/Provider*/        provider clients (Stremio / IPTV / Twitch targets)
Sources/Feature*Core/     feature state, coordinators, pure logic
Sources/Feature*/         SwiftUI views
Sources/AppRuntime/       process-scoped services
Sources/AppShell/         tvOS composition root
Tests/<Module>Tests/      module tests
docs/ tools/
```

- Shared behavior belongs in `CoreModels`, a `Feature*Core`, or `AppRuntime`.
  App shells stay thin.
- Views in `Feature*`; view models / coordinators / policies in `Feature*Core`.
- Do not add or revive iOS/iPadOS shells or availability gates.
- `project.yml` and `Package.swift` are authoritative. Never commit the
  generated Xcode project.

## Swift

- Prefer `@Observable` + `@MainActor` for new UI-facing shared state.
- Prefer async/await and structured concurrency; own and cancel tasks.
  Prefer `.task(id:)` in views over bare `Task { }`.
- No `UserDefaults` (or equivalent) inside a `body`.
- Avoid force unwraps except at documented unrecoverable boundaries.
- Follow `docs/localization.md` for user-facing strings.
- No new third-party dependencies without an explicit ask. Never commit secrets.

## SwiftUI (tvOS)

- Preserve native focus / navigation wrappers; do not import iPhone/iPad
  gesture layouts.
- Use the two-parameter `onChange` variant; prefer `Button` over
  `onTapGesture` unless location/count is required.
- Use shared theme/metrics — no `UIScreen.main.bounds` or new hard-coded
  spacing sprawl.
- Prefer dedicated `View` structs for complex subviews; avoid new `AnyView`
  unless a boundary requires it.
- `#Preview` when previewable; otherwise document the hosted fixture.
- Move logic into view models / coordinators. Views register, render, and call
  typed actions.

### Settings copy and placement

Start with the label and current value. Add help only when it helps someone
choose or understand a consequence. On Apple TV, keep help with its setting in
the detail pane or form. Keep engine tables in
[playback-engines.md](playback-engines.md), not in pickers.

### Hero continuity

Shared between Home and detail:

- **One wordmark reveal** — no title→logo swap; Home Play/Watchlist stay usable
  immediately; do not gate the foreground on artwork.
- **Home slides stay opaque** — loaded slides must not fade/dim on change or pull.
- **Ready detail artwork stays immediate** — first-load fades only for missing art.
- **Reserve async action slots** (e.g. trailer) from the first frame.
- **Landscape seeds only** — never stretch a portrait poster into the hero.
- **Scope navigation** to the owning tab stack.

See [page-loading-scaffold.md](page-loading-scaffold.md#hero-stages).

## State and lifecycle

Follow [state-management.md](state-management.md): named coordinator, root
injection, surface registration, deterministic harness. Do not add ad-hoc
foreground refresh in view bodies.

### Never hide a transient state behind a wall-clock delay

Loading affordances come from **known state**, not timers. Home skeleton only
without a persisted snapshot; detail episode skeleton only after an explicit
season switch when episodes are not yet in hand.

### Reserve geometry with `PlozzReservedPlaceholder`

Use `PlozzReservedPlaceholder` / rails so layout does not jump when content
lands (`isPending` = laid out, `revealsPlaceholder` = painted). Both are state,
never time.

## Tests

- Named fixtures in `TestSupport*`.
- Prefer `swift test --package-path …` for module packages; use existing
  `tools/run-tests.sh` helpers when Apple runners are available.
- Unit tests cover decisions; hosted tests cover focus / rendering / lifecycle.

## Comments and PRs

- Comments explain why and invariants, not restated formatted output.
- Focused diffs; `tools/generate-project.sh`; follow
  [CONTRIBUTING](../.github/CONTRIBUTING.md) and [CLAUDE.md](../CLAUDE.md).
