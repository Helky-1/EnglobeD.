#if canImport(SwiftUI)
import SwiftUI

public extension View {
    func adaptiveStatusOverlay<Status: View>(
        isPresented: Bool, alignment: Alignment = .bottom, bottomPadding: CGFloat? = nil,
        @ViewBuilder status: () -> Status
    ) -> some View {
        overlay {
            AdaptiveStatusOverlay(
                isPresented: isPresented, alignment: alignment, bottomPadding: bottomPadding,
                status: status()
            )
        }
    }
}

private struct AdaptiveStatusOverlay<Status: View>: View {
    let isPresented: Bool
    let alignment: Alignment
    let bottomPadding: CGFloat?
    let status: Status
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var measuredArea: CGRect?

    var body: some View {
        status
            .padding(.bottom, bottomPadding ?? TransientStatusLayout.bottomPadding)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: alignment)
    }
}

#endif
