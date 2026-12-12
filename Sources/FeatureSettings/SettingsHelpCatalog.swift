import Foundation

/// Stable identifiers for contextual Settings help copy.
public enum LocalizedHelp: String, CaseIterable, Sendable, Equatable {
    /// Toggle that enables IntroDB / community skip markers.
    case useIntroDB
}

/// Central catalog of Settings help strings. Views look up copy here instead of
/// inlining long explanations next to every control.
public enum SettingsHelpCatalog: Sendable {
    public struct Entry: Equatable, Sendable {
        public var id: LocalizedHelp
        public var title: LocalizedStringResource
        public var body: LocalizedStringResource
    }

    public static func entry(for help: LocalizedHelp) -> Entry {
        switch help {
        case .useIntroDB:
            return Entry(
                id: .useIntroDB,
                title: LocalizedStringResource(
                    "settings.help.useIntroDB.title",
                    defaultValue: "Use IntroDB",
                    comment: "Settings help title for the Use IntroDB toggle."
                ),
                body: LocalizedStringResource(
                    "settings.help.useIntroDB.body",
                    defaultValue: "Looks up intro, recap, credits and post-credits markers from IntroDB (and TheIntroDB for gaps) when your title has IMDb or TMDB IDs. Markers never auto-skip an intro unless you choose Auto for that kind.",
                    comment: "Settings help body for the Use IntroDB toggle."
                )
            )
        }
    }

    public static var allEntries: [Entry] {
        LocalizedHelp.allCases.map(entry(for:))
    }
}
