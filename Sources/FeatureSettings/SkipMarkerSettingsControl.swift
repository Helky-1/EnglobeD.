#if canImport(SwiftUI)
import CoreModels
import CoreUI
import EnglobeDCore
import SwiftUI

public struct SkipMarkerSettingsControl: View {
    @Bindable private var model: PlaybackSettingsModel
    public init(model: PlaybackSettingsModel) {
        self.model = model
    }

    public var body: some View {
        SettingsControlRows {
            SkipMarkerEnableControl(model: model)
            if model.settings.skipMarkersEnabled {
                SettingsPageLink {
                    SkipMarkerSettingsView(model: model)
                } label: {
                    SettingsDisclosureLabel { Text("Customize") }
                }
                .buttonStyle(SettingsFormButtonStyle())
                .accessibilityIdentifier("skip-marker-settings")
            }
        }
    }
}

private struct SkipMarkerEnableControl: View {
    @Bindable var model: PlaybackSettingsModel

    var body: some View {
        Toggle("Skip intros, credits & more", isOn: Binding(
            get: { model.settings.skipMarkersEnabled },
            set: { model.settings.setSkipMarkersEnabled($0) }
        ))
        .accessibilityIdentifier("skip-markers-enabled")
        .settingsSearchAnchor(
            "skip-intros",
            fallbackFor: model.settings.skipMarkersEnabled ? [] : SettingsSearchCatalog.targets(on: .skipMarkers)
        )
    }
}

public struct SkipMarkerSettingsView: View {
    @Bindable private var model: PlaybackSettingsModel
    private let initialKind: MediaSegment.Kind?
    private let initialCategory: ContentCategory?
    @State private var selectedKind: MediaSegment.Kind?

    public init(
        model: PlaybackSettingsModel, initialKind: MediaSegment.Kind? = nil,
        initialCategory: ContentCategory? = nil
    ) {
        self.model = model
        self.initialKind = initialKind
        self.initialCategory = initialCategory
    }

    public var body: some View {
        if !model.settings.skipMarkersEnabled {
            SettingsFormLayout(
                title: Text("Intros, credits & more"),
                rows: [SettingsSplitRow(id: "skip-enable", title: "Enable") {
                    SkipMarkerEnableControl(model: model)
                }], showsBack: true
            )
        } else if let initialKind, let initialCategory, model.settings.skipContentCategories.contains(initialCategory) {
            SkipMarkerContentSettingsView(model: model, kind: initialKind)
        } else {
            content
        }
    }

    private var content: some View {
        SettingsFormLayout(title: Text("Intros, credits & more"), rows: rows, showsBack: true)
    }

    private var rows: [SettingsSplitRow] {
        [
            SettingsSplitRow(id: "skip-default", title: "Default behavior") {
                SkipMarkerRuleControls(model: model, scope: .defaultBehavior)
            }.labeledControl(),
            SettingsSplitRow(id: "skip-content", title: "Enable for") {
                SettingsControlRows {
                    SkipMarkerContentControls(model: model)
                }
            },
            SettingsSplitRow(id: "skip-kinds", title: "Markers") {
                SettingsControlRows {
                    ForEach(MediaSegment.Kind.skippable, id: \.self) { kind in
                        SettingsPageLink {
                            SkipMarkerContentSettingsView(model: model, kind: kind)
                        } label: {
                            SettingsDisclosureLabel { Text(kind.settingsTitle) }
                        }
                        .buttonStyle(SettingsFormButtonStyle())
                        .accessibilityIdentifier("skip-marker-\(kind.rawValue)")
                    }
                }
            }.labeledControl(),
            SettingsSplitRow(id: "skip-offer", title: "Skip button display") {
                SkipOfferDurationControl()
            }.labeledControl(),
            SettingsSplitRow(id: "skip-community", title: "Use IntroDB") {
                SkipMarkerCommunityControl(model: model)
            }.labeledControl()
        ]
    }
}

public struct SkipMarkerContentSettingsView: View {
    @Bindable private var model: PlaybackSettingsModel
    private let kind: MediaSegment.Kind
    private let categories: [ContentCategory] = [.movie, .tvShow, .anime]

    public init(model: PlaybackSettingsModel, kind: MediaSegment.Kind) {
        self.model = model
        self.kind = kind
    }

    public var body: some View {
        SettingsFormLayout(
            title: Text(kind.settingsTitle),
            rows: categories.map { category in
                SettingsSplitRow(id: "skip-\(category.rawValue)", title: category.displayName) {
                    controls(for: category)
                }.labeledControl()
            },
            showsBack: true
        )
    }

    private func controls(for category: ContentCategory) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            SkipMarkerRuleControls(model: model, scope: .content(kind, category))
                .disabled(!model.settings.skipContentCategories.contains(category))
            if !model.settings.skipContentCategories.contains(category) {
                Text("Disabled on the previous page.")
                    .settingsHelperText()
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

private struct SkipMarkerContentControls: View {
    @Bindable var model: PlaybackSettingsModel

    var body: some View {
        ForEach([ContentCategory.movie, .tvShow, .anime], id: \.self) { category in
            Toggle(isOn: Binding(
                get: { model.settings.skipContentCategories.contains(category) },
                set: { enabled in
                    if enabled { model.settings.skipContentCategories.insert(category) }
                    else { model.settings.skipContentCategories.remove(category) }
                }
            )) {
                Text(category.displayName)
            }
            .accessibilityIdentifier("skip-content-\(category.rawValue)")
            .settingsSearchAnchor(
                "skip-content-\(category.rawValue)",
                fallbackFor: model.settings.skipContentCategories.contains(category) ? [] :
                    SettingsSearchCatalog.entries.filter { $0.skipKind != nil && $0.contentCategory == category }.map(\.id)
            )
        }
    }
}

private struct SkipMarkerCommunityControl: View {
    @Bindable var model: PlaybackSettingsModel
    private let help = SettingsHelpCatalog.entry(for: .useIntroDB)

    var body: some View {
        SettingsDescribedControl {
            Toggle(help.title, isOn: $model.settings.useCommunityMarkers)
                .accessibilityIdentifier("skip-community-markers")
                .accessibilityHint(Text(help.body))
        } description: {
            Text(help.body)
        }
        .settingsSearchAnchor("community-markers")
    }
}

/// "Durée d'affichage du bouton" — manual Skip offer window via ``PlayerRules``.
private struct SkipOfferDurationControl: View {
    /// Seeded in `onAppear` from ``PlayerRules`` — never read prefs while building `body`.
    @State private var seconds: Int = PlayerRules.defaultSkipOfferSeconds

    var body: some View {
        SettingsDescribedControl {
            SettingsStepper(
                options: PlayerRules.skipOfferSecondOptions,
                selection: Binding(
                    get: { seconds },
                    set: { value in
                        seconds = value
                        PlayerRules.setSkipOfferSeconds(value)
                    }
                ),
                label: "Button display duration",
                verbatimTitle: { "\($0) sec" }
            )
            .accessibilityIdentifier("skip-offer-seconds")
        } description: {
            Text(
                "How long the Skip button stays on screen in Ask mode before it hides. Never auto-skips an intro.",
                comment: "Explains the Skip button display duration setting."
            )
        }
        .settingsSearchAnchor("skip-offer-seconds")
        .onAppear { seconds = PlayerRules.skipOfferSeconds() }
    }
}

enum SkipBehavior: CaseIterable, Hashable {
    case useDefault, manual, instant, delayed, off

    var title: LocalizedStringResource {
        switch self {
        case .useDefault: "Use default"
        case .off: "Off"
        case .manual: "Show skip button"
        case .instant: "Skip instantly"
        case .delayed: "Skip after"
        }
    }

    init(mode: SkipIntrosMode, delay: Int) {
        switch mode {
        case .off: self = .off
        case .on: self = .manual
        case .autoInstant: self = .instant
        case .autoDelay: self = delay == 0 ? .instant : .delayed
        }
    }
}

struct SkipMarkerRuleControls: View {
    enum Scope {
        case defaultBehavior
        case content(MediaSegment.Kind, ContentCategory)
    }

    @Bindable var model: PlaybackSettingsModel
    let scope: Scope
    @Environment(\.locale) private var locale

    private var title: LocalizedStringResource {
        switch scope {
        case .defaultBehavior: "Default behavior"
        case .content(_, let category): category.displayName
        }
    }
    private var identifier: String {
        switch scope {
        case .defaultBehavior: "default"
        case .content(let kind, let category): "\(kind.rawValue)-\(category.rawValue)"
        }
    }

    private var searchID: String {
        switch scope {
        case .defaultBehavior: return "skip-default"
        case .content(let kind, let category): return "skip-rule-\(kind.rawValue)-\(category.rawValue)"
        }
    }

    private var delaySearchID: String {
        switch scope {
        case .defaultBehavior: return "skip-default-delay"
        case .content: return "\(searchID)-delay"
        }
    }
    var behaviors: [SkipBehavior] {
        switch scope {
        case .defaultBehavior:
            model.settings.skipIntros == .off ? [.manual, .instant, .delayed, .off] : [.manual, .instant, .delayed]
        case .content: SkipBehavior.allCases
        }
    }
    var behavior: Binding<SkipBehavior> {
        Binding(
            get: {
                switch scope {
                case .defaultBehavior:
                    return SkipBehavior(mode: model.settings.skipIntros, delay: model.settings.configuredSkipDelay())
                case .content(let kind, let category):
                    if model.settings.usesDefaultSkipRule(for: kind, category: category) { return .useDefault }
                    return SkipBehavior(
                        mode: model.settings.configuredSkipMode(for: kind, category: category),
                        delay: model.settings.configuredSkipDelay(for: kind, category: category)
                    )
                }
            },
            set: { value in
                var settings = model.settings
                if value == .useDefault {
                    if case .content(let kind, let category) = scope {
                        settings.useDefaultSkipRule(for: kind, category: category)
                    } else {
                        preconditionFailure("Only content rules can use the shared default")
                    }
                    model.settings = settings
                    return
                }
                let mode: SkipIntrosMode = switch value {
                case .off: .off
                case .manual: .on
                case .instant: .autoInstant
                case .delayed: .autoDelay
                case .useDefault: preconditionFailure("Handled above")
                }
                switch scope {
                case .defaultBehavior:
                    if value == .delayed, settings.configuredSkipDelay() == 0 {
                        settings.setSkipAutomaticDelay(PlaybackSettings.default.skipAutomaticDelaySeconds)
                    }
                    settings.setConfiguredSkipMode(mode)
                case .content(let kind, let category):
                    if value == .delayed, settings.configuredSkipDelay(for: kind, category: category) == 0 {
                        settings.setSkipAutomaticDelay(
                            PlaybackSettings.default.skipAutomaticDelaySeconds, for: kind, category: category
                        )
                    }
                    settings.setConfiguredSkipMode(mode, for: kind, category: category)
                }
                model.settings = settings
            }
        )
    }
    private var delay: Binding<Int> {
        Binding(
            get: {
                switch scope {
                case .defaultBehavior: model.settings.configuredSkipDelay()
                case .content(let kind, let category): model.settings.configuredSkipDelay(for: kind, category: category)
                }
            },
            set: { seconds in
                switch scope {
                case .defaultBehavior: model.settings.setSkipAutomaticDelay(seconds)
                case .content(let kind, let category):
                    model.settings.setSkipAutomaticDelay(seconds, for: kind, category: category)
                }
            }
        )
    }

    var body: some View {
        SettingsControlRows(nonTVSpacing: 12) {
            SettingsMenuRow(title: title, value: selectionSummary) {
                SkipBehaviorMenuContent(behaviors: behaviors, selection: behavior)
            }
            .accessibilityIdentifier("skip-behavior-\(identifier)")
            .settingsSearchAnchor(searchID, fallbackFor: behavior.wrappedValue == .delayed ? [] : [delaySearchID])
            if behavior.wrappedValue == .delayed {
                SettingsStepper(
                    options: PlaybackSettings.skipAutomaticDelayOptions.filter { $0 > 0 },
                    selection: delay, label: "Skip after",
                    textTitle: { seconds in
                        Text(Duration.seconds(seconds), format: .units(allowed: [.seconds], width: .wide).locale(locale))
                    }
                )
                .accessibilityIdentifier("skip-delay-\(identifier)").settingsSearchAnchor(delaySearchID)
            }
        }
    }

    private var selectionSummary: Text {
        behavior.wrappedValue == .useDefault
            ? Text("\(defaultSummary) (default)")
            : Text(behavior.wrappedValue.title)
    }

    private var defaultSummary: Text {
        let seconds = model.settings.configuredSkipDelay()
        let behavior = SkipBehavior(mode: model.settings.skipIntros, delay: seconds)
        if behavior == .delayed {
            return Text("Skip after \(Text(Duration.seconds(seconds), format: .units(allowed: [.seconds], width: .wide).locale(locale)))")
        }
        return Text(behavior.title)
    }
}

private struct SkipBehaviorMenuContent: View {
    let behaviors: [SkipBehavior]
    @Binding var selection: SkipBehavior

    var body: some View {
        ForEach(behaviors, id: \.self) { behavior in
            if behavior == .off {
                Divider()
            }
            // Native checked actions retain one selection without flattening the divider.
            Toggle(isOn: Binding(
                get: { selection == behavior },
                set: { _ in selection = behavior }
            )) {
                Text(behavior.title)
            }
            .toggleStyle(.automatic)
            .menuActionDismissBehavior(.enabled)
        }
    }
}
#endif
