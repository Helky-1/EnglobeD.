import CoreModels
import CoreUI
import SwiftUI

/// Stremio-specific presentation for `PlaybackSettings.versionSelectionMode`.
public struct StremioStreamSelectionSettings: View {
    @Binding private var selectionMode: PlaybackVersionSelectionMode?

    public init(selectionMode: Binding<PlaybackVersionSelectionMode?>) {
        _selectionMode = selectionMode
    }

    public var body: some View {
        SettingsPanel(title: "Choose stream") {
            Picker("Choose stream", selection: streamSelectionBinding) {
                Text("Manual").tag(StremioStreamSelection.manual)
                Text("Automatic").tag(StremioStreamSelection.automatic)
            }
            .pickerStyle(.segmented)
            .accessibilityIdentifier("stremio-stream-selection")
        } footer: {
            Text("Manual always asks which HTTP stream to play. Automatic picks the first playable stream from your enabled addons.")
        }
        .onAppear {
            // Stremio default is manual stream choice; persist it so playback
            // does not fall back to the generic automatic quality heuristic.
            if selectionMode == nil {
                selectionMode = .askEveryTime
            }
        }
    }

    private enum StremioStreamSelection: Hashable {
        case manual, automatic
    }

    private var streamSelectionBinding: Binding<StremioStreamSelection> {
        Binding(
            get: {
                switch selectionMode {
                case .some(.serverOrder): return .automatic
                default: return .manual
                }
            },
            set: { newValue in
                selectionMode = newValue == .automatic ? .serverOrder : .askEveryTime
            }
        )
    }
}