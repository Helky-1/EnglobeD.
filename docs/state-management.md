# State management (Englobed / tvOS)

Englobed is **tvOS-only**. Give cross-screen coordination a named owner; keep
view-local presentation state local.

## Layer ownership

| Layer | Owns |
| --- | --- |
| `CoreModels` | Domain values, policies, protocols, shared stores |
| `Feature*Core` | Observable models, coordinators, decision logic, harness seams |
| `AppRuntime` | Process-scoped services, lifecycle aggregation |
| `CoreUI` | Shared presentation and environment injection |
| `Feature*` / `AppShell` | SwiftUI wiring, surface registration, view-only state |
| App root | Composition, coordinator injection, lifecycle adapters |

Views may own ephemeral presentation state. They must not own cross-screen
timing, platform thresholds, or provider refresh policy. Preserve profile /
account / parental-authorization boundaries after suspension.

## Coordination pattern

1. Name the invariant and its owner.
2. Separate policy from adapters.
3. Define a named coordinator / state machine with typed events; cancel
   superseded work; recheck profile/account identity after suspension.
4. Inject at the root (`@State` + `@Environment`).
5. Register only the visible surface.
6. Deterministic harness with a fake clock — no wall-clock sleeps.
7. Update the owning module README when invariants change.

## Content refresh coordinator

`ContentRefreshCoordinator` (`FeatureHomeCore`) is the reference:

- Profile owns tvOS timing / action mapping.
- Each mounted page has a distinct `ContentRefreshSurfaceID`.
- Profile changes invalidate pending work; root replaces profile-scoped models.
- Views use `.contentRefreshSurface(...)` with stable identity + visibility.
- Only the top visible surface receives work; `.task(id:)` cancels on hide.
- Monotonic clock; idempotent lifecycle callbacks.

### Refresh behavior

- **Home**: silent revalidation on foreground; short in-app absence gate — see
  [refresh-and-watch-state](feature-home/refresh-and-watch-state.md).
- **Series detail**: re-fetch item / seasons / resume; preserve explicit season
  choice.
- **Episode/movie detail**: watch-state only — no children reload or navigation.
- Do not add a second foreground-refresh path beside the coordinator.

## Home first paint and retention

- Skeleton only when no persisted snapshot exists (state, not time).
- Reloads against already-shown content stay silent until replacements are ready.
- Empty network results must not clear painted content.
- Snapshots are not pruned on “accounts not loaded yet”.
- Hero replaced only by non-empty curation; Continue Watching cards stay painted
  while aggregates refresh.

## Detail opening pipeline

1. Subject → 2. Children → 3. Opening child’s content (prefetch; do not wait for
a view pass to choose the opening season). Reserve geometry with
`PlozzReservedPlaceholder`. Multi-account reads go through `Fanout` when still
present; Englobed sources are Stremio / IPTV / Twitch, not media servers.

## Tests, comments, PR scope

Named constants and shared fixtures in `TestSupport*`. Comments explain why.
One owner change per PR; no generated Xcode projects in the diff.
