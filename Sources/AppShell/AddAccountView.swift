#if canImport(SwiftUI)
import SwiftUI

import CoreModels
import CoreUI
import FeatureAuth
import FeatureDiscovery
import FeatureDiscoveryCore

/// Chooses a provider and opens its connection flow before adding the account.
struct AddAccountView: View {
    let deviceID: String
    let canReturnToApp: Bool
    let onMediaBrowserServerSelected: (MediaServer) -> Void
    let onAuthenticated: (UserSession) throws -> Void
    let onIPTVAuthenticated: (UserSession) throws -> Void
    let onCancel: () -> Void
    var onSetUpFromAnotherDevice: (() -> Void)?
    let onSkipSource: (() -> Void)?
    let onCloseSetup: (() -> Void)?
    let onLeaveProvider: (() -> Void)?
    let initialIPTVPlaylist: LiveTVPlaylistSource?
    let reconnectingIPTV: UserSession?

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var choice: ProviderKind?
    @State private var navigationDirection: OnboardingNavigationDirection = .forward
    @State private var pageIsReady = true
    @State private var isTransitioning = false

    init(
        deviceID: String,
        canReturnToApp: Bool,
        initialProvider: ProviderKind? = nil,
        initialIPTVPlaylist: LiveTVPlaylistSource? = nil,
        reconnectingIPTV: UserSession? = nil,
        onMediaBrowserServerSelected: @escaping (MediaServer) -> Void,
        onSignedInSession: @escaping (UserSession) throws -> Void,
        onIPTVAuthenticated: ((UserSession) throws -> Void)? = nil,
        onCancel: @escaping () -> Void,
        onSetUpFromAnotherDevice: (() -> Void)? = nil,
        onSkipSource: (() -> Void)? = nil,
        onCloseSetup: (() -> Void)? = nil,
        onLeaveProvider: (() -> Void)? = nil
    ) {
        self.deviceID = deviceID
        self.initialIPTVPlaylist = initialIPTVPlaylist
        self.reconnectingIPTV = reconnectingIPTV
        self.canReturnToApp = canReturnToApp
        self.onMediaBrowserServerSelected = onMediaBrowserServerSelected
        self.onAuthenticated = onSignedInSession
        self.onIPTVAuthenticated = onIPTVAuthenticated ?? onSignedInSession
        self.onCancel = onCancel
        self.onSetUpFromAnotherDevice = onSetUpFromAnotherDevice
        self.onSkipSource = onSkipSource
        self.onCloseSetup = onCloseSetup
        self.onLeaveProvider = onLeaveProvider
        _choice = State(initialValue: initialProvider == .iptv ? .iptv : nil)
    }

    var body: some View {
        ZStack {
            ZStack { pageContent }
                .id(pageID)
                .geometryGroup()
                .transition(pageTransition)
                .allowsHitTesting(!isTransitioning)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .ignoresSafeArea(.container, edges: .vertical)
    }

    @ViewBuilder
    private var pageContent: some View {
        switch choice {
        case .none:
            chooser
        case .iptv:
            IPTVSignInView(
                deviceID: deviceID, address: initialIPTVPlaylist?.playlistURL.absoluteString ?? "",
                name: initialIPTVPlaylist?.name ?? "",
                guideAddress: initialIPTVPlaylist?.guideURLs.first?.absoluteString ?? "",
                guideURLs: initialIPTVPlaylist?.guideURLs ?? [],
                reconnecting: reconnectingIPTV,
                onAuthenticated: onIPTVAuthenticated, onCancel: navigateBackToChooser
            )
        default:
            VStack(spacing: 16) {
                Text("This source is not available in this build.")
                Button("Back", action: navigateBackToChooser)
            }
        }
    }

    private var chooser: some View {
        ProviderChooserView(
            showsBranding: !canReturnToApp,
            showsBackButton: canReturnToApp,
            onBack: onCancel,
            onSelectIPTV: { transition(to: .iptv, direction: .forward) },
            onSetUpFromAnotherDevice: onSetUpFromAnotherDevice, onSkipSource: onSkipSource,
            onCloseSetup: onCloseSetup
        )
    }

    private var pageTransition: AnyTransition {
        OnboardingPageMotion.transition(
            direction: navigationDirection,
            reduceMotion: reduceMotion
        )
    }

    private var pageID: String {
        switch choice {
        case .none: "providerChooser"
        case .iptv: "iptv"
        default: "unavailable"
        }
    }

    private func navigateBackToChooser() {
        onLeaveProvider?()
        transition(to: nil, direction: .backward)
    }

    private func transition(to destination: ProviderKind?, direction: OnboardingNavigationDirection) {
        guard !isTransitioning else { return }
        isTransitioning = true
        pageIsReady = false
        navigationDirection = direction
        withAnimation(
            OnboardingPageMotion.animation(reduceMotion: reduceMotion),
            completionCriteria: .logicallyComplete
        ) {
            choice = destination
        } completion: {
            pageIsReady = true
            isTransitioning = false
        }
    }
}

private struct ProviderChooserView: View {
    let showsBranding: Bool
    let showsBackButton: Bool
    let onBack: () -> Void
    let onSelectIPTV: () -> Void
    var onSetUpFromAnotherDevice: (() -> Void)?
    let onSkipSource: (() -> Void)?
    let onCloseSetup: (() -> Void)?
    @FocusState private var focusedIPTV: Bool

    var body: some View {
        ZStack(alignment: .topLeading) {
            HStack(spacing: 72) {
                if showsBranding { FirstRunBranding() }
                Button(action: onSelectIPTV) {
                    HStack(spacing: 24) {
                        ProviderBrandMark(provider: .iptv, size: 64)
                        Text(verbatim: ProviderKind.iptv.displayName)
                            .font(.system(size: 32, weight: .semibold))
                        Spacer(minLength: 24)
                        Image(systemName: "chevron.forward")
                    }
                    .padding(24)
                    .frame(width: 720, height: 88)
                }
                .buttonStyle(SettingsFocusButtonStyle(size: .contained))
                .focused($focusedIPTV)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            if showsBackButton {
                Button(action: onBack) {
                    Label("Back", systemImage: "chevron.backward")
                }
                .buttonStyle(.bordered)
            }

            if let onCloseSetup {
                Button("Close", action: onCloseSetup)
                    .frame(maxWidth: .infinity, alignment: .trailing)
            }

            if let onSetUpFromAnotherDevice {
                Button(action: onSetUpFromAnotherDevice) {
                    Label("Set up from another device", systemImage: "qrcode")
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
            } else if let onSkipSource {
                Button("Not Now", action: onSkipSource)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
            }
        }
        .padding(.horizontal, 80)
        .padding(.vertical, 64)
        .defaultFocus($focusedIPTV, true)
        .onAppear { focusedIPTV = true }
    }
}

private struct FirstRunBranding: View {
    var body: some View {
        VStack(spacing: 16) {
            VStack(spacing: 0) {
                PlozzBrandArtwork(.neutral)
                    .frame(width: 128, height: 128)
                PlozzBrandArtwork(.wordmark)
                    .frame(width: 224, height: 112)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(verbatim: "Plozz"))
            Text("Free forever and open source.")
                .font(.system(size: 22, weight: .medium))
                .plozzForeground(.secondary)
        }
        .frame(width: 480)
    }
}

#endif