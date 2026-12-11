import Foundation
import StremioKit

/// Debounces Stremio library progress writes (30–60 s cadence + pause/stop).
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
        pending[item.id] = item
        if force {
            lastFlush[item.id] = now
            pending[item.id] = nil
            return item
        }
        if let previous = lastFlush[item.id], now.timeIntervalSince(previous) < minimumInterval {
            return nil
        }
        lastFlush[item.id] = now
        pending[item.id] = nil
        return item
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
}
