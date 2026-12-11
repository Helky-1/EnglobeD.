#if canImport(SwiftUI)
import CoreModels
import CoreUI
import SwiftUI

struct SettingsLibrariesRow: View {
    let accounts: [Account]
    let isAccountIncluded: (String) -> Bool
    var icon = "externaldrive.connected.to.line.below"

    var body: some View {
        SettingsSectionButton(
            title: Text(SettingsCopy.sources), icon: icon,
            subtitleContent: AnyView(SettingsLibrarySourcesSummary(
                accounts: accounts, isAccountIncluded: isAccountIncluded
            )), route: .myLibraries
        )
    }

    static func watchedServerGroups(
        in accounts: [Account], isAccountIncluded: (String) -> Bool
    ) -> [ServerAccountGroup] {
        SettingsLibrarySourcesSummary.watchedServerGroups(
            in: accounts, isAccountIncluded: isAccountIncluded
        )
    }
}

/// The added sources this profile watches, independent of library discovery.
public struct SettingsLibrarySourcesSummary: View {
    private let accounts: [Account]
    private let isAccountIncluded: (String) -> Bool
    @Environment(ProfilesModel.self) private var profiles: ProfilesModel?

    public init(accounts: [Account], isAccountIncluded: @escaping (String) -> Bool) {
        self.accounts = accounts
        self.isAccountIncluded = isAccountIncluded
    }

    public var body: some View {
        let groups = Self.watchedServerGroups(in: accounts, isAccountIncluded: isAccountIncluded,
                                              names: profiles?.activeProfile.sourceNames)
        if groups.isEmpty {
            Text("No sources yet")
        } else {
            HStack(alignment: .center, spacing: 10) {
                let visible = Array(groups.prefix(3))
                let overflow = groups.count - visible.count
                ForEach(Array(visible.enumerated()), id: \.element.serverKey) { index, group in
                    if index > 0 { Text(verbatim: "·") }
                    HStack(spacing: 8) {
                        ProviderIcon(
                            provider: group.providerKind, size: 24,
                            mediaShareTransport: group.transportKind
                        )
                        .scaleEffect(1.3)
                        .padding(.horizontal, 4)
                        Text(verbatim: group.serverName)
                            .fontWeight(.medium)
                            .lineLimit(1)
                    }
                }
                if overflow > 0 {
                    Text("· +\(overflow) more")
                        .fixedSize()
                }
            }
            .accessibilityElement(children: .combine)
        }
    }

    static func watchedServerGroups(
        in accounts: [Account], isAccountIncluded: (String) -> Bool, names: [String: String]? = nil
    ) -> [ServerAccountGroup] {
        accounts.filter { isAccountIncluded($0.id) }.map { account in
            ServerAccountGroup(serverKey: account.id, serverName: names?[account.id] ?? account.server.name,
                               providerKind: account.server.provider, accounts: [account])
        }
    }
}

#endif
