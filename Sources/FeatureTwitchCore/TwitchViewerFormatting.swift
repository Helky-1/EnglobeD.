import Foundation

public enum TwitchViewerFormatting {
    /// Spectateurs : `1.2K`, `3.4M`, ou entier sous 1000.
    public static func format(_ count: Int) -> String {
        let value = max(0, count)
        switch value {
        case 1_000_000...:
            let millions = Double(value) / 1_000_000
            return String(format: millions >= 10 ? "%.0fM" : "%.1fM", millions)
        case 1_000...:
            let thousands = Double(value) / 1_000
            return String(format: thousands >= 10 ? "%.0fK" : "%.1fK", thousands)
        default:
            return "\(value)"
        }
    }
}
