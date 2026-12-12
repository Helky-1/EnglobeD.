import AppIntents
import SwiftUI
import AppShell
import AppRuntime
import CoreModels
import CoreUI
import FeatureSettings
import TopShelfKit
#if DEBUG
import FeaturePlayback
#endif

/// Englobed — Apple TV client for Stremio, IPTV, and Twitch (fork of Plozz).
@main
struct PlozzApp: App {
    @State private var launchProfiles: ProfilesModel?
    @State private var shell = LazyViewState<AppState>()
    @State private var launchSignpost = EnglobedSignposts.begin(.launchToFirstFrame)
    #if DEBUG
    @State private var showsSubtitleFileMatchPreview = SubtitleFileMatchPreview.isRequested()
    #endif

    init() {
        // Keep init light: no network. Profile restore and Top Shelf revoke stay
        // bounded; client sessions for Stremio/IPTV/Twitch start lazily per tab.
        if !TopShelfSettingsModel.shared.settings.isEnabled { TopShelfPublisher.revoke() }
        _ = AppInstallation.current
        _launchProfiles = State(initialValue: SyncSetupLaunchPreparation.prepareProfiles())
        ProcessSignalPolicy.ignoreBrokenPipe()
        URLCache.shared = URLCache(
            memoryCapacity: 64 * 1024 * 1024,   // 64 MB in memory
            diskCapacity: 512 * 1024 * 1024,    // 512 MB on disk
            directory: nil
        )
        MainActor.assumeIsolated { MainThreadStallProbe.startIfRequested() }
        HeroArtDiagnostics.armLatchIfTracing()
    }

    var body: some Scene {
        WindowGroup {
            // tvOS has no per-app language control in Settings.app, so this is the
            // only way a household can run Englobed in a language other than the
            // device's. See CoreUI.AppLanguageScope.
            AppLanguageScope {
                if !ReleaseChannelLaunch.shared.isReady {
                    ProgressView()
                } else if let launchProfiles {
                    #if DEBUG
                    if showsSubtitleFileMatchPreview {
                        SubtitleFileMatchPreview {
                            showsSubtitleFileMatchPreview = false
                        }
                    } else {
                        RootView(appState: shell.value { AppState(profilesModel: launchProfiles) })
                    }
                    #else
                    RootView(appState: shell.value { AppState(profilesModel: launchProfiles) })
                    #endif
                } else {
                    ICloudSetupUnavailableView {
                        launchProfiles = SyncSetupLaunchPreparation.prepareProfiles()
                    }
                }
            }
            .onAppear { EnglobedSignposts.end(launchSignpost) }
            // Back must never quit the app just because focus hasn't settled —
            // see `TVBackButtonGuard`.
            .tvBackButtonGuard()
            .environment(SearchPlozzIntent.inbox)
            .plozzBrandScope()
            .diagnosticRecordingStatus()
        }
    }
}

struct SearchPlozzIntent: ShowInAppSearchResultsIntent {
    static let title: LocalizedStringResource = "Search Englobed"
    static let searchScopes: [StringSearchScope] = [.general, .movies, .tv]
    @MainActor static let inbox = TVSearchIntentInbox()

    @Parameter(title: "Search")
    var criteria: StringSearchCriteria

    @MainActor
    func perform() async throws -> some IntentResult {
        Self.inbox.submit(criteria.term)
        return .result()
    }
}
