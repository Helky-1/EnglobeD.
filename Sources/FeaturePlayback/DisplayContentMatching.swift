#if canImport(SwiftUI)
import Foundation
import AVKit
import UIKit

/// tvOS Match Content for the key window's display.
enum DisplayContentMatching {
    /// Unknown counts as on, so a veil still covers a switch nothing has ruled out.
    @MainActor static var isEnabled: Bool {
        displayManager?.isDisplayCriteriaMatchingEnabled ?? true
    }

    @MainActor static var displayManager: AVDisplayManager? {
        UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .flatMap(\.windows)
            .first(where: \.isKeyWindow)?.avDisplayManager
    }
}
#endif
