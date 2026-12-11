import Observation
import SwiftUI
import UIKit

@MainActor
@Observable
public final class SettingsSearchRequest {
    public let targetID: String
    public var revealed = false
    fileprivate var hasMountedAnchor = false

    public init(targetID: String) { self.targetID = targetID }
}

public struct SettingsSearchLanding<Content: View>: View {
    @State private var request: SettingsSearchRequest
    private let content: () -> Content

    public init(targetID: String, @ViewBuilder content: @escaping () -> Content) {
        _request = State(initialValue: SettingsSearchRequest(targetID: targetID))
        self.content = content
    }

    public var body: some View {
        ScrollViewReader { proxy in
            content()
                .environment(request)
                .environment(\.settingsSearchScroll, { id in proxy.scrollTo(id, anchor: .center) })
                .task {
                    await Task.yield()
                    guard !Task.isCancelled, !request.revealed else { return }
                    proxy.scrollTo("settings-search-group", anchor: .center)
                    proxy.scrollTo(request.targetID, anchor: .center)
                }
        }
    }
}

private struct SettingsSearchScrollKey: EnvironmentKey {
    static let defaultValue: (@MainActor (String) -> Void)? = nil
}

private extension EnvironmentValues {
    var settingsSearchScroll: (@MainActor (String) -> Void)? {
        get { self[SettingsSearchScrollKey.self] }
        set { self[SettingsSearchScrollKey.self] = newValue }
    }
}

public extension View {
    func settingsSearchAnchor(
        _ id: String, fallbackFor: [String] = [], clearListRowBackground: Bool = false,
        focusAction: (@MainActor () -> Void)? = nil
    ) -> some View {
        modifier(SettingsSearchAnchor(anchorID: id, fallbackFor: fallbackFor,
                                      clearListRowBackground: clearListRowBackground, focusAction: focusAction))
    }

    /// Register the containing native List cell before its lazy controls are created.
    func settingsSearchGroup(_ targets: [String]) -> some View {
        modifier(SettingsSearchGroup(targets: targets))
    }
}

private struct SettingsSearchGroup: ViewModifier {
    let targets: [String]
    @Environment(SettingsSearchRequest.self) private var request: SettingsSearchRequest?

    func body(content: Content) -> some View {
        content.id(request.map { targets.contains($0.targetID) } == true
            ? "settings-search-group" : "settings-search-group-\(targets.joined(separator: "-"))")
    }
}

private struct SettingsSearchAnchor: ViewModifier {
    let anchorID: String
    let fallbackFor: [String]
    let clearListRowBackground: Bool
    var focusAction: (@MainActor () -> Void)?
    @Environment(SettingsSearchRequest.self) private var request: SettingsSearchRequest?
    @Environment(\.settingsSearchScroll) private var scroll
    @FocusState private var focused: Bool
    @State private var highlighted = false
    @Environment(\.settingsPageContext) private var page

    private var id: String {
        guard let target = request?.targetID, fallbackFor.contains(target) else { return anchorID }
        return target
    }

    private var canReveal: Bool {
        page?.isCurrent ?? true
    }

    func body(content: Content) -> some View {
        content
            .id(id)
            .onAppear {
                if request?.targetID == id { request?.hasMountedAnchor = true }
            }
            .focused($focused)
            .background {
                if canReveal, let request, request.targetID == id, !request.revealed {
                    SettingsSearchFocusReady {
                        guard canReveal, !request.revealed else { return }
                        if let focusAction { focusAction() }
                        else { focused = true }
                        request.revealed = true
                    }
                }
            }
            .task(id: canReveal) {
                guard canReveal, let request, request.targetID == id, !request.revealed else { return }
                await Task.yield()
                guard !Task.isCancelled else { return }
                scroll?(id)
            }
    }
}

/// Native menus register their focusable view during layout, after SwiftUI's task starts.
private struct SettingsSearchFocusReady: UIViewRepresentable {
    let onReady: @MainActor () -> Void

    func makeUIView(context: Context) -> ReadyView { ReadyView(onReady: onReady) }
    func updateUIView(_ view: ReadyView, context: Context) {
        view.onReady = onReady
        view.setNeedsLayout()
    }

    final class ReadyView: UIView {
        var onReady: @MainActor () -> Void
        private var scheduled = false

        init(onReady: @escaping @MainActor () -> Void) {
            self.onReady = onReady
            super.init(frame: .zero)
            isUserInteractionEnabled = false
        }

        required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

        override func layoutSubviews() {
            super.layoutSubviews()
            guard window != nil, bounds.width > 0, bounds.height > 0, !scheduled else { return }
            scheduled = true
            DispatchQueue.main.async { [weak self] in
                guard let self, window != nil else { return }
                onReady()
            }
        }
    }
}

