#if canImport(UIKit) && canImport(SwiftUI)
import SwiftUI
import CoreModels
import CoreUI

struct DiscMenuPlayerContent: View {
    let model: PlayerViewModel
    let state: DiscMenuPlaybackState
    let dismiss: () -> Void
    let showVideos: () -> Void
    @State private var showsActions = false
    @State private var pendingAction: (() -> Void)?
    @FocusState private var menuFocused: Bool
    @FocusState private var actionFocused: Bool

    var body: some View {
        ZStack {
            VideoSurfaceContainer(
                engine: model.videoEngine, zoom: .init(),
                fitsInsideSafeArea: false
            )
            .ignoresSafeArea()
            DiscMenuArtwork(state: state)
            if let failure = state.failure {
                PlaybackFailureView(
                    title: "Disc menu unavailable", message: failure, report: nil
                ) {
                    Button("Retry") { model.retryDiscMenu() }.plozzActionButton()
                    Button("Play video") { model.playVideoWithoutMenus() }.discPlaybackActionButton()
                    Button("Disc videos", action: showVideos).discPlaybackActionButton()
                    Button("Try another region") { tryAnotherRegion() }.discPlaybackActionButton()
                    Button("Close", action: dismiss).discPlaybackActionButton()
                }
                .onExitCommand(perform: dismiss)
            } else {
                if !showsActions && !model.showsDiscVideos {
                    Button { state.sendKey(16) } label: {
                        Color.clear.contentShape(Rectangle())
                    }
                    .buttonStyle(DiscMenuInputStyle())
                    .focusEffectDisabled()
                    .accessibilityLabel("Select")
                    .accessibilityIdentifier("disc-menu-select")
                    .focused($menuFocused)
                    .onMoveCommand {
                        switch $0 {
                        case .up: state.sendKey(12)
                        case .down: state.sendKey(13)
                        case .left: state.sendKey(14)
                        case .right: state.sendKey(15)
                        @unknown default: break
                        }
                    }
                    .onPlayPauseCommand { model.togglePlayPause() }
                    .onExitCommand { showsActions = true }
                    .onAppear { menuFocused = true }
                }
            }
        }
        .discPlaybackSheet(isPresented: $showsActions, onDismiss: performPendingAction) {
            DiscPlaybackDialog(title: "Disc menu", close: { showsActions = false }) {
                actionButton("Open disc menu") { state.openMenu() }
                    .focused($actionFocused)
                actionButton("Play video") { model.playVideoWithoutMenus() }
                actionButton("Disc videos", action: showVideos)
                actionButton("Try another region", action: tryAnotherRegion)
                actionButton("Close player", action: dismiss)
            }
            .defaultFocus($actionFocused, true, priority: .userInitiated)
        }
    }

    private struct DiscMenuInputStyle: ButtonStyle {
        func makeBody(configuration: Configuration) -> some View {
            configuration.label
        }
    }

    private func tryAnotherRegion() {
        model.retryDiscMenu(region: state.region == 1 ? 2 : state.region == 2 ? 4 : 1)
    }

    private func actionButton(_ title: LocalizedStringResource, action: @escaping () -> Void) -> some View {
        Button { performAfterDismissal(action) } label: {
            Text(title)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(8)
        }
        .discPlaybackActionButton()
        .buttonBorderShape(.roundedRectangle(radius: 16))
    }

    private func performAfterDismissal(_ action: @escaping () -> Void) {
        pendingAction = action
        showsActions = false
    }

    private func performPendingAction() {
        let action = pendingAction
        pendingAction = nil
        menuFocused = true
        action?()
    }

}

struct DiscMenuArtwork: View {
    let state: DiscMenuPlaybackState

    var body: some View {
        if let image = state.image {
            GeometryReader { geometry in
                Image(uiImage: image)
                    .resizable().scaledToFit()
                    .frame(width: geometry.size.width, height: geometry.size.height)
                    .allowsHitTesting(false)
            }
            .ignoresSafeArea()
        }
    }
}

#endif
