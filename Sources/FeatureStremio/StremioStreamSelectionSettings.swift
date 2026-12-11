import CoreModels
import CoreUI
import FeatureStremioCore
import SwiftUI

/// Stremio-specific presentation for `PlaybackSettings.versionSelectionMode`.
public struct StremioStreamSelectionSettings: View {
    @Binding private var selectionMode: PlaybackVersionSelectionMode?

    public init(selectionMode: Binding<PlaybackVersionSelectionMode?>) {
        _selectionMode = selectionMode
    }

    public var body: some View {
        SettingsPanel(title: Self.panelTitle) {
            Picker(Self.panelTitle, selection: preferenceBinding) {
                Text(StremioStreamSelectionPreference.manual.title)
                    .tag(StremioStreamSelectionPreference.manual)
                Text(StremioStreamSelectionPreference.automatic.title)
                    .tag(StremioStreamSelectionPreference.automatic)
            }
            .pickerStyle(.segmented)
            .accessibilityIdentifier("stremio-stream-selection")
        } footer: {
            Text(Self.footer)
        }
        .onAppear {
            // Stremio default is manual stream choice; persist it so playback
            // does not fall back to the generic automatic quality heuristic.
            if selectionMode == nil {
                selectionMode = StremioStreamSelectionPreference.manual.versionSelectionMode
            }
        }
    }

    private var preferenceBinding: Binding<StremioStreamSelectionPreference> {
        Binding(
            get: { StremioStreamSelectionPreference(versionSelectionMode: selectionMode) },
            set: { selectionMode = $0.versionSelectionMode }
        )
    }

    private static let panelTitle = LocalizedStringResource(
        "stremio.streamSelection.title",
        defaultValue: "Choose stream",
        comment: "Stremio settings panel title for manual vs automatic stream picking."
    )

    private static let footer = LocalizedStringResource(
        "stremio.streamSelection.footer",
        defaultValue: "Manual always asks which HTTP stream to play. Automatic picks the first playable stream from your enabled addons.",
        comment: "Footer explaining Stremio Choose stream modes."
    )
}