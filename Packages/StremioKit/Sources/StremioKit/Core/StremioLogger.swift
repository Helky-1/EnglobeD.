import Foundation

/// Injectable logger for StremioKit. Default is a no-op; never log secrets.
public protocol StremioLogger: Sendable {
    func debug(_ message: @autoclosure () -> String)
    func info(_ message: @autoclosure () -> String)
    func warning(_ message: @autoclosure () -> String)
    func error(_ message: @autoclosure () -> String)
}

/// Discards all log messages.
public struct NoOpStremioLogger: StremioLogger {
    public init() {}

    public func debug(_ message: @autoclosure () -> String) {}
    public func info(_ message: @autoclosure () -> String) {}
    public func warning(_ message: @autoclosure () -> String) {}
    public func error(_ message: @autoclosure () -> String) {}
}
