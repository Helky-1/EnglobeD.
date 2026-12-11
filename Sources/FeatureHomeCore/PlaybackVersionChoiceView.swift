#if canImport(SwiftUI)
import CoreModels
import CoreUI
import SwiftUI

public extension View {
    func playbackVersionChoice(_ model: PlaybackVersionChoiceModel) -> some View {
        modifier(PlaybackVersionChoicePresentation(model: model))
    }
}

private struct PlaybackVersionChoicePresentation: ViewModifier {
    let model: PlaybackVersionChoiceModel

    func body(content: Content) -> some View {
        // The player is already a full-screen presentation. A second cover
        // would disappear/cancel the playback owner while it waits for a choice.
        content
            .disabled(model.prompt != nil)
            .allowsHitTesting(model.prompt == nil)
            .accessibilityHidden(model.prompt != nil)
            .overlay {
                if model.prompt != nil {
                    GeometryReader { geometry in
                        ZStack {
                            PlozzDialogBackdrop()
                            ViewThatFits(in: .vertical) {
                                PlaybackVersionChoiceView(model: model)
                                    .fixedSize(horizontal: false, vertical: true)
                                PlaybackVersionChoiceView(model: model)
                            }
                            .frame(width: min(1_100, max(0, geometry.size.width - 64)))
                            .plozzSurface(.overlay, cornerRadius: 32)
                            .accessibilityElement(children: .contain)
                            .accessibilityIdentifier("version-choice-dialog")
                            // Bound the proposal without stretching the card's surface.
                            .frame(maxHeight: min(860, max(0, geometry.size.height - 64)))
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                    }
                }
            }
    }
}

public struct PlaybackVersionChoiceView: View {
    let model: PlaybackVersionChoiceModel
    @Environment(\.themePalette) private var palette

    public init(model: PlaybackVersionChoiceModel) { self.model = model }

    public var body: some View {
        if let prompt = model.prompt {
            VStack(spacing: 0) {
                PlaybackVersionChoiceContent(model: model, prompt: prompt)
                Button("Cancel") { model.cancelPrompt(prompt.id) }
                    .plozzActionButton(role: .secondary)
                    .accessibilityIdentifier("version-choice-cancel")
                    .padding()
            }
            .onExitCommand { model.cancelPrompt(prompt.id) }
        }
    }
}


private struct PlaybackVersionChoiceContent: View {
    let model: PlaybackVersionChoiceModel
    let prompt: PlaybackVersionChoiceModel.Prompt

    var body: some View {
        if prompt.needsIntroduction {
            FirstUseChoiceView(
                symbol: "square.stack",
                title: "How should versions be selected?",
                actions: [
                    .init("Ask every time", identifier: "version-choice-ask") {
                        model.chooseMode(.askEveryTime, promptID: prompt.id)
                    },
                    .init("Choose automatically", identifier: "version-choice-automatic") {
                        model.chooseMode(.automatic, promptID: prompt.id)
                    },
                    .init("Use first from server", identifier: "version-choice-server-order") {
                        model.chooseMode(.serverOrder, promptID: prompt.id)
                    }
                ],
                footer: "Change this any time in Settings > Playback > Version selection.",
                titleAccessory: AnyView(AutomaticVersionInfoButton())
            )
        } else {
            PlaybackVersionChoiceList(prompt: prompt) {
                model.chooseVersion($0, promptID: prompt.id)
            }
        }
    }
}

private struct PlaybackVersionChoiceList: View {
    let prompt: PlaybackVersionChoiceModel.Prompt
    let select: (String) -> Void
    @Environment(\.locale) private var locale
    @Environment(\.themePalette) private var palette
    @FocusState private var focusedID: String?
    @ScaledMetric(relativeTo: .headline) private var headingSize: CGFloat = 34

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                Text("Choose a version")
                    .font(.system(size: headingSize, weight: .semibold))
                    .foregroundStyle(palette.primaryText)
                    .accessibilityAddTraits(.isHeader)
                Text(verbatim: prompt.item.title)
                    .font(.headline)
                    .foregroundStyle(palette.secondaryText)
                ForEach(prompt.versions) { version in
                    MediaVersionChoiceButton(
                        presentation: .init(version, locale: locale),
                        isSelected: prompt.selectedVersionID == version.id,
                        isFocused: focusedID == version.id
                    ) {
                        select(version.id)
                    }
                    .focused($focusedID, equals: version.id)
                    .accessibilityIdentifier("version-choice-\(version.id)")
                }
            }
            .padding(32)
            .frame(maxWidth: 1_100, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
        .defaultFocus($focusedID, prompt.selectedVersionID ?? prompt.versions.first?.id, priority: .userInitiated)
        .onAppear { focusedID = prompt.selectedVersionID ?? prompt.versions.first?.id }
    }
}

#endif
