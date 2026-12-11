#if canImport(SwiftUI)
import CoreModels
import SwiftUI

private struct VersionPickerAudioLanguageKey: EnvironmentKey {
    static let defaultValue: String? = nil
}

public extension EnvironmentValues {
    var versionPickerAudioLanguage: String? {
        get { self[VersionPickerAudioLanguageKey.self] }
        set { self[VersionPickerAudioLanguageKey.self] = newValue }
    }
}

public struct MediaVersionChoiceButton: View {
    private let presentation: MediaVersion.PickerPresentation
    private let isSelected: Bool
    private let isFocused: Bool
    private let isEnabled: Bool
    private let blockReason: String?
    private let action: () -> Void
    @Environment(\.themePalette) private var palette
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.locale) private var locale
    @Environment(\.versionPickerAudioLanguage) private var preferredAudioLanguage

    public init(
        presentation: MediaVersion.PickerPresentation,
        isSelected: Bool = false,
        isFocused: Bool = false,
        isEnabled: Bool = true,
        blockReason: String? = nil,
        action: @escaping () -> Void
    ) {
        self.presentation = presentation
        self.isSelected = isSelected
        self.isFocused = isFocused
        self.isEnabled = isEnabled && blockReason == nil
        self.blockReason = blockReason
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            label
                .padding(.horizontal, 6)
                .padding(.vertical, 8)
                .opacity(isEnabled ? 1 : 0.45)
                .environment(\.themePalette, isFocused && isEnabled ? .light : palette)
                .environment(\.colorScheme, isFocused && isEnabled ? .light : colorScheme)
        }
        .plozzActionButton(role: .secondary)
        .buttonBorderShape(.roundedRectangle(radius: 16))
        .disabled(!isEnabled)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityHint(blockReason.map(Text.init(verbatim:)) ?? Text(""))
    }

    private var label: some View {
        let languages = presentation.prioritizedAudioLanguages(
            preferredLanguage: preferredAudioLanguage ?? LanguageMatch.deviceLanguageCode,
            locale: locale
        )
        return HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 8) {
                if let summary = presentation.summaryWithoutBadges {
                    Text(verbatim: summary)
                        .font(.subheadline.weight(.medium))
                        .fixedSize(horizontal: false, vertical: true)
                } else if presentation.badges.isEmpty {
                    Text("Original")
                }
                if let releaseName = presentation.releaseName {
                    Text(verbatim: MediaSourceDisplayName.wrappingFileName(releaseName))
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .lineLimit(nil)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityLabel(Text(verbatim: releaseName))
                }
                if let blockReason {
                    Text(verbatim: blockReason)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if !presentation.badges.isEmpty {
                    versionBadges(languages: languages)
                        .environment(\.mediaBadgeScale, 1.7)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if isSelected {
                Image(systemName: "checkmark")
                    .font(.subheadline.weight(.semibold))
                    .accessibilityHidden(true)
            }
        }
        .multilineTextAlignment(.leading)
    }

    @ViewBuilder
    private func versionBadges(languages: [String]) -> some View {
        if languages.count == 2 {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: badgeSpacing) {
                    formatBadges
                    languageBadge("\(languages[0]) | +1", languages: languages)
                }
                .fixedSize(horizontal: true, vertical: true)
                VStack(alignment: .leading, spacing: 6) {
                    WrappingHStackLayout(spacing: badgeSpacing, lineSpacing: 6) { formatBadges }
                    ViewThatFits(in: .horizontal) {
                        languageBadge(languages.joined(separator: " | "), languages: languages)
                            .fixedSize(horizontal: true, vertical: true)
                        WrappingHStackLayout(spacing: badgeSpacing, lineSpacing: 6) {
                            ForEach(languages, id: \.self) { language in
                                languageBadge(language, languages: [language])
                            }
                        }
                    }
                }
            }
        } else {
            WrappingHStackLayout(spacing: badgeSpacing, lineSpacing: 6) {
                formatBadges
                if let language = languages.first {
                    languageBadge(
                        languages.count > 1 ? "\(language) | +\(languages.count - 1)" : language,
                        languages: languages
                    )
                }
            }
        }
    }

    private var badgeSpacing: CGFloat {
        MetadataBadgeSpacing.betweenBadges
    }

    private var formatBadges: some View {
        ForEach(presentation.formatBadges) { badge in
            versionBadge(badge)
        }
    }

    private func versionBadge(_ badge: MediaBadge) -> some View {
        MetadataMediaBadgeChip(badge: badge, adjacentSpacing: badgeSpacing)
    }

    private func languageBadge(_ label: String, languages: [String]) -> some View { // l10n:content - language names already resolved for the current locale.
        versionBadge(MediaBadge(label, style: .audio))
            .accessibilityLabel(Text(verbatim: languages.joined(separator: ", ")))
    }
}

/// A sheet entry point shared by player and context-menu version actions.
public struct MediaVersionPicker: View {
    private let versions: [MediaVersion]
    private let selectedVersionID: String?
    private let title: LocalizedStringKey
    private let footer: LocalizedStringKey?
    private let onSelect: (String) -> Void
    private let loadVersions: MediaVersionInventoryLoader?
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale
    @FocusState private var focusedID: String?

    public init(
        versions: [MediaVersion],
        selectedVersionID: String?,
        title: LocalizedStringKey = "Version",
        footer: LocalizedStringKey? = nil,
        loadVersions: MediaVersionInventoryLoader? = nil,
        onSelect: @escaping (String) -> Void
    ) {
        self.versions = versions
        self.selectedVersionID = selectedVersionID
        self.title = title
        self.footer = footer
        self.onSelect = onSelect
        self.loadVersions = loadVersions
    }

    public var body: some View {
        NavigationStack {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 12) {
                    MediaVersionInventoryContent(versions: versions, loadVersions: loadVersions) { inventory in
                        ForEach(inventory) { version in
                            MediaVersionChoiceButton(
                                presentation: .init(version, locale: locale),
                                isSelected: version.id == selectedVersionID,
                                isFocused: focusedID == version.id,
                                blockReason: version.selectionBlockReason
                            ) {
                                dismiss()
                                onSelect(version.id)
                            }
                            .focused($focusedID, equals: version.id)
                            .disabled(version.selectionBlockReason != nil)
                            .accessibilityIdentifier("version-choice-\(version.id)")
                        }
                        .onAppear { focusedID = selectedVersionID ?? inventory.first?.id }
                    }
                    if let footer {
                        Text(footer)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(16)
            }
            .navigationTitle(versions.contains(where: \.isExternalSource) ? "Sources" : title)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .defaultFocus($focusedID, selectedVersionID ?? versions.first?.id)
        }
    }
}
#endif
