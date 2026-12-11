import CoreModels
import Foundation
import Observation
import ProviderStremio
import StremioKit

@MainActor
@Observable
public final class StremioAddonsSettingsViewModel {
    public private(set) var descriptors: [AddonDescriptor] = []
    public private(set) var sections: OrderedVisibilityList.Sections<String> = .init(enabled: [], disabled: [])
    public private(set) var isLoading = false
    public private(set) var isRefreshing = false
    public private(set) var issue: LocalizedStringResource?

    public let accountID: String
    private let authKey: String
    private let preferenceStore: StremioAddonPreferenceStore
    private let fetchAddons: @Sendable (String, Bool) async throws -> [AddonDescriptor]
    @ObservationIgnored private var loadTask: Task<Void, Never>?
    @ObservationIgnored private var generation = UUID()

    public init(
        accountID: String,
        authKey: String,
        preferenceStore: StremioAddonPreferenceStore = StremioAddonPreferenceStore(),
        fetchAddons: @escaping @Sendable (String, Bool) async throws -> [AddonDescriptor] = { authKey, refresh in
            try await StremioProvider.fetchAddons(authKey: authKey, refresh: refresh)
        }
    ) {
        self.accountID = accountID
        self.authKey = authKey
        self.preferenceStore = preferenceStore
        self.fetchAddons = fetchAddons
    }

    public var requiredDisabled: Set<String> {
        Set(descriptors.filter(\.manifest.behaviorHints.configurationRequired).map(\.transportUrl))
    }

    public func descriptor(for transportURL: String) -> AddonDescriptor? {
        descriptors.first { $0.transportUrl == transportURL }
    }

    public func startLoading() {
        cancel()
        let current = generation
        isLoading = descriptors.isEmpty
        loadTask = Task { [weak self] in
            await self?.load(refresh: false, generation: current, showsProgress: true)
        }
    }

    public func refresh() {
        let current = generation
        isRefreshing = true
        loadTask?.cancel()
        loadTask = Task { [weak self] in
            await self?.load(refresh: true, generation: current, showsProgress: false)
        }
    }

    public func persist(_ sections: OrderedVisibilityList.Sections<String>) {
        self.sections = sections
        let preferences = StremioAddonPreferences(sections: sections)
        preferenceStore.save(preferences, accountID: accountID)
    }

    public func cancel() {
        generation = UUID()
        loadTask?.cancel()
        loadTask = nil
        isLoading = false
        isRefreshing = false
    }

    private func load(refresh: Bool, generation: UUID, showsProgress: Bool) async {
        issue = nil
        do {
            let remote = try await fetchAddons(authKey, refresh)
            try Task.checkCancellation()
            guard self.generation == generation else { return }
            descriptors = remote
            let merged = StremioAddonPreferences.merged(saved: preferenceStore.load(accountID: accountID), descriptors: remote)
            sections = merged.sections(for: remote)
            preferenceStore.save(merged, accountID: accountID)
        } catch {
            guard self.generation == generation, !Task.isCancelled else { return }
            if let error = error as? StremioError {
                issue = error.userFacingMessage
            } else {
                issue = "Couldn't load your Stremio addons. Try again."
            }
        }
        if showsProgress { isLoading = false }
        isRefreshing = false
    }
}