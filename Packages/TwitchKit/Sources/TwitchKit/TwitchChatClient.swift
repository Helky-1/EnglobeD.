import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
#if canImport(Combine)
import Combine
#endif

/// IRC Twitch anonyme (`justinfan`) — lecture seule, emotes natives via tags IRC.
/// Parsing hors MainActor ; tampon borné ; publication par lots ≤ 5 Hz.
@MainActor
public final class TwitchChatClient: TwitchChatClientObserving {
    public static let endpoint = URL(string: "wss://irc-ws.chat.twitch.tv:443")!
    public static let maxBufferedMessages = 200
    /// Intervalle minimum entre deux publications de lot (≤ 5 Hz).
    public static let publishIntervalNanoseconds: UInt64 = 200_000_000

#if canImport(Combine)
    @Published public private(set) var messages: [TwitchChatMessage] = []
    @Published public private(set) var isConnected = false
    @Published public private(set) var channel: String?
#else
    public private(set) var messages: [TwitchChatMessage] = []
    public private(set) var isConnected = false
    public private(set) var channel: String?
#endif

    private var task: URLSessionWebSocketTask?
    private var receiveTask: Task<Void, Never>?
    private var reconnectTask: Task<Void, Never>?
    private var publishTask: Task<Void, Never>?
    private var pending: [TwitchChatMessage] = []
    private var catalog: [String: URL] = [:]
    private var hasCapAck = false
    private var hasSentJoin = false
    private var wantsConnection = false
    private var reconnectAttempt = 0
    private let maxReconnectDelay: TimeInterval = 30

    public init() {}

    public func connect(channel login: String) {
        let normalized = login.lowercased()
        wantsConnection = true
        if channel == normalized, task != nil, isConnected { return }
        openSocket(channel: normalized, clearMessages: channel != normalized)
    }

    /// Idempotent : annule reconnexion / réception et vide l’état local.
    public func disconnect() {
        wantsConnection = false
        reconnectTask?.cancel()
        reconnectTask = nil
        reconnectAttempt = 0
        tearDownSocket()
        channel = nil
        pending = []
        messages = []
    }

    private func openSocket(channel login: String, clearMessages: Bool) {
        tearDownSocket()
        channel = login
        hasCapAck = false
        hasSentJoin = false
        if clearMessages {
            pending = []
            messages = []
        }
        ensurePublishLoop()

        let session = URLSession(configuration: .default)
        let socket = session.webSocketTask(with: Self.endpoint)
        task = socket
        socket.resume()
        sendHandshake()
        receiveTask = Task { [weak self] in
            await self?.receiveLoop()
        }
    }

    private func tearDownSocket() {
        receiveTask?.cancel()
        receiveTask = nil
        publishTask?.cancel()
        publishTask = nil
        task?.cancel(with: .goingAway, reason: nil)
        task = nil
        isConnected = false
        hasCapAck = false
        hasSentJoin = false
    }

    private func scheduleReconnect() {
        guard wantsConnection, let channel else { return }
        reconnectTask?.cancel()
        let attempt = reconnectAttempt
        reconnectAttempt = min(reconnectAttempt + 1, 8)
        let delay = min(maxReconnectDelay, pow(2.0, Double(attempt)))
        reconnectTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))
            guard !Task.isCancelled else { return }
            guard let self, self.wantsConnection else { return }
            self.openSocket(channel: channel, clearMessages: false)
        }
    }

    private func sendHandshake() {
        send("PASS SCHMOOPIIE")
        send("NICK justinfan\(Int.random(in: 10_000..<99_999))")
        send("CAP REQ :twitch.tv/tags twitch.tv/commands")
    }

    private func sendJoinIfNeeded() {
        guard !hasSentJoin, let channel else { return }
        send("JOIN #\(channel)")
        hasSentJoin = true
    }

    /// Uniquement commandes IRC de protocole — jamais de PRIVMSG sortant.
    private func send(_ command: String) {
        task?.send(.string(command + "\r\n")) { _ in }
    }

    private func receiveLoop() async {
        while !Task.isCancelled {
            guard let task else { break }
            do {
                let frame = try await task.receive()
                let raw: String
                switch frame {
                case .string(let text):
                    raw = text
                case .data(let data):
                    raw = String(decoding: data, as: UTF8.self)
                @unknown default:
                    continue
                }
                let catalogSnapshot = catalog
                let parsed = await Task.detached(priority: .utility) {
                    TwitchChatLineParser.parseBatch(raw, catalog: catalogSnapshot)
                }.value
                applyParsed(parsed)
            } catch {
                isConnected = false
                if !Task.isCancelled, wantsConnection {
                    scheduleReconnect()
                }
                break
            }
        }
    }

    private func applyParsed(_ batch: TwitchChatParseBatch) {
        if batch.sawCapAck {
            hasCapAck = true
            sendJoinIfNeeded()
        }
        for pong in batch.pongs {
            send(pong)
        }
        if batch.joined {
            isConnected = true
            reconnectAttempt = 0
        }
        if !batch.messages.isEmpty {
            pending.append(contentsOf: batch.messages)
            if pending.count > Self.maxBufferedMessages {
                pending.removeFirst(pending.count - Self.maxBufferedMessages)
            }
        }
    }

    private func ensurePublishLoop() {
        guard publishTask == nil else { return }
        publishTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: Self.publishIntervalNanoseconds)
                guard !Task.isCancelled else { break }
                await self?.flushPending()
            }
        }
    }

    private func flushPending() {
        guard !pending.isEmpty else { return }
        var next = messages
        next.append(contentsOf: pending)
        pending.removeAll(keepingCapacity: true)
        if next.count > Self.maxBufferedMessages {
            next.removeFirst(next.count - Self.maxBufferedMessages)
        }
        messages = next
    }
}

#if canImport(Combine)
public typealias TwitchChatClientObserving = ObservableObject
#else
public protocol TwitchChatClientObserving: AnyObject {}
#endif

/// Parsing IRC hors MainActor.
public enum TwitchChatLineParser: Sendable {
    public static func parseBatch(_ raw: String, catalog: [String: URL]) -> TwitchChatParseBatch {
        var pongs: [String] = []
        var messages: [TwitchChatMessage] = []
        var sawCapAck = false
        var joined = false

        for piece in raw.components(separatedBy: "\r\n") where !piece.isEmpty {
            if piece.hasPrefix("PING") {
                pongs.append("PONG :tmi.twitch.tv")
                continue
            }
            if piece.contains(" CAP ") && piece.contains(" ACK ") {
                sawCapAck = true
                continue
            }
            if piece.contains(" 366 ") {
                joined = true
                continue
            }
            if let message = parsePRIVMSG(piece, catalog: catalog) {
                messages.append(message)
            }
        }
        return TwitchChatParseBatch(
            messages: messages,
            pongs: pongs,
            sawCapAck: sawCapAck,
            joined: joined
        )
    }

    public static func parsePRIVMSG(_ line: String, catalog: [String: URL] = [:]) -> TwitchChatMessage? {
        var rest = Substring(line)
        var tags: [String: String] = [:]

        if rest.first == "@" {
            guard let spaceIdx = rest.firstIndex(of: " ") else { return nil }
            let tagString = rest[rest.index(after: rest.startIndex)..<spaceIdx]
            for pair in tagString.split(separator: ";") {
                let kv = pair.split(separator: "=", maxSplits: 1, omittingEmptySubsequences: false)
                if kv.count == 2 { tags[String(kv[0])] = String(kv[1]) }
                else if kv.count == 1 { tags[String(kv[0])] = "" }
            }
            rest = rest[rest.index(after: spaceIdx)...]
        }

        guard let privIdx = rest.range(of: " PRIVMSG ") else { return nil }
        let afterPriv = rest[privIdx.upperBound...]
        guard let colonIdx = afterPriv.firstIndex(of: ":") else { return nil }
        let text = String(afterPriv[afterPriv.index(after: colonIdx)...])
        let username = tags["display-name"]
            ?? tags["login"]
            ?? String(rest.prefix(while: { $0 != "!" && $0 != " " }).drop(while: { $0 == ":" }))
        let messageEmotes = TwitchChatTokenizer.twitchEmoteURLs(from: tags, message: text)
        let segments = TwitchChatTokenizer.segments(
            text: text,
            messageEmoteURLs: messageEmotes,
            catalog: catalog
        )
        return TwitchChatMessage(
            username: username.isEmpty ? "anon" : username,
            colorHex: tags["color"].flatMap { $0.isEmpty ? nil : $0 },
            text: text,
            segments: segments
        )
    }
}

public struct TwitchChatParseBatch: Sendable {
    public let messages: [TwitchChatMessage]
    public let pongs: [String]
    public let sawCapAck: Bool
    public let joined: Bool

    public init(
        messages: [TwitchChatMessage],
        pongs: [String],
        sawCapAck: Bool,
        joined: Bool
    ) {
        self.messages = messages
        self.pongs = pongs
        self.sawCapAck = sawCapAck
        self.joined = joined
    }
}
