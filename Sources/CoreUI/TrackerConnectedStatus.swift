#if canImport(SwiftUI)
import SwiftUI

public struct TrackerConnectedStatus: View {
    private let username: String?

    public init(username: String? = nil) {
        self.username = username
    }

    public var body: some View {
        Label {
            if let username {
                Text("Connected as \(username)")
            } else {
                Text("Connected")
            }
        } icon: {
            Image(systemName: "checkmark.seal.fill")
        }
        .font(.headline)
        .foregroundStyle(.green)
    }
}
#endif
