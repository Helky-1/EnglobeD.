import Foundation
import TwitchKit

/// Tampon chat borné (tests / logique hors client réseau).
public struct TwitchChatBuffer: Sendable {
    public private(set) var messages: [TwitchChatMessage]
    public let capacity: Int

    public init(capacity: Int = TwitchChatClient.maxBufferedMessages, messages: [TwitchChatMessage] = []) {
        self.capacity = max(1, capacity)
        self.messages = Array(messages.suffix(self.capacity))
    }

    public mutating func append(_ batch: [TwitchChatMessage]) {
        guard !batch.isEmpty else { return }
        messages.append(contentsOf: batch)
        if messages.count > capacity {
            messages.removeFirst(messages.count - capacity)
        }
    }

    public mutating func reset() {
        messages.removeAll(keepingCapacity: true)
    }
}
