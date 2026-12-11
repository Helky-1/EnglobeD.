#if canImport(SwiftUI)
import CoreModels
import CoreUI
import SwiftUI

public struct HeroLogoSizeControl: View {
    @Binding private var size: HeroLogoSize
    private let textSize: Binding<HeroTextSize>?
    private let surface: HeroLogoSizing.Surface
    private let showsLibraryPreview: Bool
    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(
        size: Binding<HeroLogoSize>, textSize: Binding<HeroTextSize>? = nil,
        surface: HeroLogoSizing.Surface, showsLibraryPreview: Bool = false
    ) {
        _size = size
        self.textSize = textSize
        self.surface = surface
        self.showsLibraryPreview = showsLibraryPreview
    }

    private var layout: HeroLogoSizing.Layout {
        surface == .showcase ? .showcase : .television
    }

    private var position: Binding<Int> {
        Binding(get: { size.position }, set: { size = HeroLogoSize.allSizes[$0] })
    }

    private var textPosition: Binding<Int>? {
        textSize.map { size in
            Binding(get: { size.wrappedValue.position }, set: { size.wrappedValue = HeroTextSize.allSizes[$0] })
        }
    }

    private var searchPrefix: String {
        if showsLibraryPreview { return "recommended" }
        switch surface {
        case .home: return "hero"
        case .showcase: return "showcase"
        case .detail: return "detail"
        }
    }

    private var preview: some View {
        HeroLogoSizePreview(
            size: size, surface: surface, layout: layout,
            textSize: textSize?.wrappedValue ?? .default, cornerRadius: 0
        )
        .animation(reduceMotion ? nil : .easeOut(duration: 0.16), value: size)
        .animation(reduceMotion ? nil : .easeOut(duration: 0.16), value: textSize?.wrappedValue)
    }

    public var body: some View {
        HStack(spacing: SettingsFormMetrics.groupInset) {
            if surface == .detail || showsLibraryPreview {
                Color.clear
                    .frame(width: surface == .detail ? 400 : 320)
                    .frame(minHeight: surface == .detail ? 300 : 180)
                    .overlay {
                        preview
                            .aspectRatio(surface == .detail ? 4.0 / 3.0 : 16.0 / 9.0, contentMode: .fill)
                    }
                    .clipShape(RoundedRectangle(cornerRadius: SettingsRowMetrics.formRowCornerRadius))
            }
            VStack(alignment: .leading, spacing: 8) {
                SettingsStepper(
                    options: Array(HeroLogoSize.allSizes.indices), selection: position, compact: true,
                    label: "Logo size", labelWidth: 160, rangeLabels: ("Small", "Large"),
                    inlineRange: true,
                    title: { $0 == HeroLogoSize.default.position ? "Default" : "\($0 + 1) of \(HeroLogoSize.allSizes.count)" }
                )
                .accessibilityIdentifier("logo-size-adjustment")
                .settingsSearchAnchor("\(searchPrefix)-logo-size")
                if let textPosition {
                    SettingsStepper(
                        options: Array(HeroTextSize.allSizes.indices), selection: textPosition, compact: true,
                        label: "Text size", labelWidth: 160, rangeLabels: ("Small", "Large"),
                        inlineRange: true,
                        title: {
                            $0 == HeroTextSize.default.position ? "Default" : "\($0 + 1) of \(HeroTextSize.allSizes.count)"
                        }
                    )
                    .accessibilityIdentifier("text-size-adjustment")
                    .settingsSearchAnchor("\(searchPrefix)-text-size")
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .fixedSize(horizontal: false, vertical: true)
        .focusSection()
        .environment(\.settingsFormRowsFlushLeading, false)
        .accessibilityElement(children: .contain)
                .frame(maxWidth: 720)
                .clipShape(RoundedRectangle(cornerRadius: PlozzTheme.Metrics.Radius.content))
    }

}
#endif
