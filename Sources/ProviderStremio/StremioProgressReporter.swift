import Foundation
import StremioKit

/// Debounces Stremio library progress writes (45 s cadence + pause/stop/background).
///
/// Writes are coalesced per library item id on a single actor so concurrent
/// playback ticks never race. Never replaces a remote `timeOffset` that is
/// already ahead unless `force` is set (pause/stop/background).
actor StremioProgressReporter {
    private let minimumInterval: TimeInterval
    private var lastFlush: [String: Date] = [:]
    private var pending: [String: LibraryItem] = [:]
    private let clock: @Sendable () -> Date

    init(minimumInterval: TimeInterval = 45, clock: @escaping @Sendable () -> Date = { Date() }) {
        self.minimumInterval = minimumInterval
        self.clock = clock
    }

    /// Returns the item to persist when a flush is due; nil when still within the debounce window.
    func consider(
        _ item: LibraryItem,
        force: Bool
    ) -> LibraryItem? {
        let now = clock()
        if let existing = pending[item.id] ?? nil,
           existing.state.timeOffset > item.state.timeOffset,
           !force {
            // Keep the more advanced pending offset.
            return nil
        }
        pending[item.id] = preferNewerProgress(incoming: item, existing: pending[item.id])
        if force {
            lastFlush[item.id] = now
            let flushed = pending[item.id]
            pending[item.id] = nil
            return flushed
        }
        if let previous = lastFlush[item.id], now.timeIntervalSince(previous) < minimumInterval {
            return nil
        }
        lastFlush[item.id] = now
        let flushed = pending[item.id]
        pending[item.id] = nil
        return flushed
    }

    func flushPending() -> [LibraryItem] {
        let items = Array(pending.values)
        let now = clock()
        for item in items {
            lastFlush[item.id] = now
        }
        pending.removeAll()
        return items
    }

    private func preferNewerProgress(incoming: LibraryItem, existing: LibraryItem?) -> LibraryItem {
        guard let existing else { return incoming }
        if incoming.state.timeOffset >= existing.state.timeOffset {
            return incoming
        }
        return existing
    }
}
