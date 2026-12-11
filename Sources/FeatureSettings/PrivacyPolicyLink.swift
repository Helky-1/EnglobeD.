#if canImport(SwiftUI)
import CoreModels
import CoreUI
import SwiftUI

public struct PrivacyPolicyLink: View {
    @State private var showsPolicy = false

    public init() {}

    public var body: some View {
        Group {
            Button {
                showsPolicy = true
            } label: {
                policyLabel
            }
            .plozzSheet(isPresented: $showsPolicy) {
                PrivacyPolicyQRCodeView()
            }
        }
        .accessibilityIdentifier("privacy-policy-link")
    }

    private var policyLabel: some View {
        Label("Privacy Policy", systemImage: "hand.raised")
    }
}

struct PrivacyPolicyQRCodeView: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    Text("Scan to read how Plozz and its connected services handle your data.")
                        .fixedSize(horizontal: false, vertical: true)
                    SettingsQRCode(string: AppLinks.privacyPolicy.absoluteString, correctionLevel: .low, centerMark: nil)
                        .frame(width: 240, height: 240)
                        .frame(maxWidth: .infinity)
                    Text(verbatim: AppLinks.privacyPolicy.absoluteString)
                        .font(.footnote)
                }
                .padding(32)
                .frame(maxWidth: 900)
                .frame(maxWidth: .infinity)
            }
            .navigationTitle("Privacy Policy")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }
}
#endif
