#if canImport(UIKit) && canImport(SwiftUI)
import CoreUI
import SwiftUI
import UIKit

public struct PlozzLogoPicker: View {
    @Environment(\.themePalette) private var palette
    @State private var failure: String?
    private let selection = PlozzBrandSelection.shared

    public init() {}

    public var body: some View {
        Group {
            HStack(alignment: .top, spacing: 16) {
                ForEach(PlozzBrand.allCases) { option($0) }
            }
        }
        .disabled(selection.changing)
        .alert("Couldn't change the app icon", isPresented: Binding(
            get: { failure != nil }, set: { if !$0 { failure = nil } }
        )) {
            Button("OK", role: .cancel) {}
        } message: { Text(verbatim: failure ?? "") }
    }

    private func option(_ brand: PlozzBrand) -> some View {
        let inset = PlozzTheme.Metrics.Radius.inset
        let radius = PlozzTheme.Metrics.Radius.panel
        let swatchHeight: CGFloat? = nil
        return PreviewCard(
            title: brand.title, isSelected: selection.current == brand,
            accent: palette.accent, compact: true, swatchHeight: swatchHeight, titleLineLimit: nil,
            titleSizeGroup: PlozzBrand.allCases.map(\.title), cornerRadius: radius, contentInset: inset,
            action: {
                Task {
                    do { try await selection.select(brand) }
                    catch { failure = error.localizedDescription }
                }
            }
        ) {
            let image = Image("BrandPreview\(brand.rawValue)").resizable().scaledToFit()
            image.clipShape(RoundedRectangle(cornerRadius: PlozzTheme.Metrics.Radius.content))
        }
        .accessibilityLabel(Text(brand.title))
        .accessibilityAddTraits(selection.current == brand ? .isSelected : [])
        .accessibilityIdentifier("plozz-logo-\(brand.rawValue)")
    }
}
#endif
