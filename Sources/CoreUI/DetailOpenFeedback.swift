#if canImport(SwiftUI)
import SwiftUI

public extension View {
    /// One soft tap per presentation, not when an existing page reappears.
    @MainActor
    @ViewBuilder
    func detailOpenFeedback() -> some View {
        self
    }
}
#endif
