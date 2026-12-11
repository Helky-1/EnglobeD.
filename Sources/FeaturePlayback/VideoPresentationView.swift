#if canImport(UIKit)
import Observation
import UIKit
import CoreUI

/// Keeps the live renderer above a dismissing controller until its next host is laid out.
final class VideoPresentationHandoff: UIView {
    private weak var output: UIView?
    private weak var originalHost: UIView?
    private var originalBounds: CGRect = .zero
    private var originalCenter: CGPoint = .zero
    private var originalTransform: CGAffineTransform = .identity
    private var completion: (() -> Void)?
    private weak var receiver: VideoPresentationView?
    private var displayLink: CADisplayLink?
    private var beforeDismissal: (() -> Void)?
    private let retainedPicture: CGRect?
    private let retainedViewportSize: CGSize

    private final class PresentationClock: NSObject {
        weak var owner: VideoPresentationHandoff?
        init(owner: VideoPresentationHandoff) { self.owner = owner }
        @objc func tick(_ link: CADisplayLink) {
            guard let owner else { link.invalidate(); return }
            owner.receivePresentedOutput()
        }
    }

    init?(engine: any VideoEngine, pictureCornerRadius: CGFloat? = nil, beforeDismissal: (() -> Void)? = nil,
          completion: @escaping () -> Void) {
        let output = engine.makeVideoOutputView()
        guard let window = output.window, !output.bounds.isEmpty else { return nil }
        let windowLayer = window.layer
        let outputLayer = output.layer
        let picture = outputLayer.convert(outputLayer.bounds, to: windowLayer)
        let viewport = output.superview.map {
            let layer = $0.layer
            return layer.convert(layer.bounds, to: windowLayer)
        } ?? picture
        let center = CGPoint(x: picture.midX, y: picture.midY)
        retainedPicture = pictureCornerRadius.map { _ in
            picture.offsetBy(dx: -viewport.minX, dy: -viewport.minY)
        }
        retainedViewportSize = viewport.size
        super.init(frame: pictureCornerRadius == nil ? window.bounds : viewport)
        self.output = output
        originalHost = output.superview
        originalBounds = output.bounds
        originalCenter = output.center
        originalTransform = output.transform
        self.completion = completion
        self.beforeDismissal = beforeDismissal
        backgroundColor = pictureCornerRadius == nil && beforeDismissal == nil ? .black : .clear
        layer.cornerRadius = pictureCornerRadius ?? 0
        isUserInteractionEnabled = false
        clipsToBounds = true
        window.addSubview(self)
        if beforeDismissal != nil {
            startPresentationClock()
            return
        }
        addSubview(output)
        if pictureCornerRadius != nil {
            output.transform = CGAffineTransform(
                scaleX: picture.width / output.bounds.width, y: picture.height / output.bounds.height)
            output.center = CGPoint(x: picture.midX - viewport.minX, y: picture.midY - viewport.minY)
        } else {
            output.center = center
        }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func canReceiveOutput(in view: VideoPresentationView) -> Bool {
        guard beforeDismissal == nil, let window, view.window === window, !view.bounds.isEmpty,
              view.layer.presentation() != nil else { return false }
        var ancestor: UIView? = view
        while let current = ancestor {
            if current.isHidden || current.alpha < 1 || current.layer.presentation()?.opacity == 0 { return false }
            ancestor = current.superview
        }
        return true
    }

    func waitForPresentation(of view: VideoPresentationView) {
        receiver = view
        startPresentationClock()
    }

    private func startPresentationClock() {
        guard displayLink == nil else { return }
        let link = CADisplayLink(target: PresentationClock(owner: self), selector: #selector(PresentationClock.tick(_:)))
        displayLink = link
        link.add(to: .main, forMode: .common)
    }

    private func receivePresentedOutput() {
        if let beforeDismissal {
            guard let window, let output, output.window === window else {
                self.beforeDismissal = nil
                beforeDismissal()
                complete()
                return
            }
            // Keep the native cover on screen until the renderer has a presented window host.
            guard layer.presentation()?.superlayer?.model() === window.layer else { return }
            if output.superview !== self {
                let center = convert(output.center, from: output.superview)
                UIView.performWithoutAnimation {
                    addSubview(output)
                    output.center = center
                }
                return
            }
            guard output.layer.presentation()?.superlayer?.model() === layer else { return }
            self.beforeDismissal = nil
            beforeDismissal()
        }
        guard let receiver else { return }
        if let retainedPicture, let output, output.superview === self,
           let window, receiver.window === window,
           let presented = receiver.layer.presentation(), !presented.bounds.isEmpty,
           retainedViewportSize.width > 0, retainedViewportSize.height > 0 {
            // Follow the receiving controller's geometry until it is fully visible.
            let target = presented.convert(presented.bounds, to: window.layer.presentation() ?? window.layer)
            let scaleX = target.width / retainedViewportSize.width
            let scaleY = target.height / retainedViewportSize.height
            UIView.performWithoutAnimation {
                frame = target
                output.transform = CGAffineTransform(
                    scaleX: retainedPicture.width * scaleX / output.bounds.width,
                    y: retainedPicture.height * scaleY / output.bounds.height)
                output.center = CGPoint(x: retainedPicture.midX * scaleX, y: retainedPicture.midY * scaleY)
            }
        }
        guard canReceiveOutput(in: receiver) else { return }
        receiver.setNeedsLayout()
        receiver.layoutIfNeeded()
    }

    func complete() {
        displayLink?.invalidate()
        displayLink = nil
        receiver = nil
        removeFromSuperview()
        // The receiving UIView has laid out; leave SwiftUI's update before changing its state.
        Task { @MainActor [weak self] in
            let completion = self?.completion
            self?.completion = nil
            completion?()
        }
    }

    func cancel(restoringOutput: Bool = false) {
        displayLink?.invalidate()
        displayLink = nil
        receiver = nil
        beforeDismissal = nil
        completion = nil
        if let output, output.superview === self {
            if restoringOutput, let originalHost, originalHost.window != nil {
                UIView.performWithoutAnimation {
                    output.transform = .identity
                    output.bounds = originalBounds
                    output.center = originalCenter
                    output.transform = originalTransform
                    originalHost.addSubview(output)
                }
            } else {
                output.removeFromSuperview()
            }
        }
        removeFromSuperview()
    }
}

/// Crops only the engine's surface. AVKit's external/PiP presentation keeps
/// owning its own sizing. Light preview colors use a separately bounded sampler.
final class VideoPresentationView: UIView {
    private var engine: (any VideoEngine)?
    private var surface: UIView?
    private var defersOffscreenAttachment = false
    private var presentationHandoff: VideoPresentationHandoff?
    private weak var pendingHandoffOutput: UIView?
    private var zoom = PlayerVideoZoom()
    private var aspectRatio: Double?
    private var fitsInsideSafeArea = false
    private var needsPictureSubtitles = false
    private var picture = VideoActivePicturePresentation()
    private var activePicture: CGRect? { picture.normalizedRect }
    private var pictureTask: Task<Void, Never>?
    private var pictureToken = UUID()
    private var pictureSuspended = false
    private var pictureObservers: [NSObjectProtocol] = []
    private final class PictureOwner {
        weak var view: VideoPresentationView?
        let token: UUID
        init(_ view: VideoPresentationView, token: UUID) { self.view = view; self.token = token }
    }
    private static var pictureOwners: [ObjectIdentifier: PictureOwner] = [:]
    private(set) var fitBounds: CGRect?
    weak var subtitleViewport: VideoSubtitleViewport? {
        didSet { subtitleViewport?.attachVideoView(self) }
    }

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .black
        clipsToBounds = true
        isUserInteractionEnabled = false
        pictureObservers = [
            NotificationCenter.default.addObserver(
                forName: UIApplication.willResignActiveNotification, object: nil, queue: .main
            ) { [weak self] _ in
                MainActor.assumeIsolated {
                    self?.pictureSuspended = true
                    self?.stopPictureSampling()
                }
            },
            NotificationCenter.default.addObserver(
                forName: UIApplication.didBecomeActiveNotification, object: nil, queue: .main
            ) { [weak self] _ in
                MainActor.assumeIsolated {
                    self?.pictureSuspended = false
                    self?.updatePictureSampling()
                }
            }
        ]
    }

    deinit {
        pictureTask?.cancel()
        for observer in pictureObservers { NotificationCenter.default.removeObserver(observer) }
        // Avoid isolated-deinit back deployment without releasing another view's analysis.
        let cleanup: @MainActor @Sendable () -> Void = {
            [engine, pictureToken, activePicture, weak subtitleViewport] in
            if let engine, Self.pictureOwners[ObjectIdentifier(engine)]?.token == pictureToken {
                Self.pictureOwners.removeValue(forKey: ObjectIdentifier(engine))
                engine.stopActivePictureAnalysis()
            }
            if activePicture != nil { subtitleViewport?.scheduleUpdate() }
        }
        if Thread.isMainThread {
            MainActor.assumeIsolated { cleanup() }
        } else {
            Task { @MainActor in cleanup() }
        }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func attach(_ engine: any VideoEngine, deferringOffscreenAttachment: Bool = false) {
        defersOffscreenAttachment = deferringOffscreenAttachment
        let changesEngine = self.engine !== engine
        if changesEngine { stopPictureSampling() }
        let output = engine.makeVideoOutputView()
        self.engine = engine
        guard output.superview !== surfaceHost else { return }
        // Native card styles can prepare an offscreen label while the previous
        // label is still presenting this same live output.
        if deferringOffscreenAttachment, output.window != nil {
            guard window != nil else { return }
            // An outgoing label can still receive updates during its removal
            // animation. It must not reclaim a renderer its replacement owns.
            if !changesEngine, surface === output { return }
        }
        attachOutput(output)
    }

    private func attachOutput(_ output: UIView) {
        guard output.superview !== surfaceHost else { return }
        if let handoff = output.superview as? VideoPresentationHandoff, !handoff.canReceiveOutput(in: self) {
            pendingHandoffOutput = output
            handoff.waitForPresentation(of: self)
            return
        }
        pendingHandoffOutput = nil
        presentationHandoff = output.superview as? VideoPresentationHandoff
        if surface?.superview === surfaceHost { surface?.removeFromSuperview() }
        output.removeFromSuperview()
        output.autoresizingMask = []
        output.isUserInteractionEnabled = false
        surface = output
        UIView.performWithoutAnimation {
            if presentationHandoff != nil {
                prepareHandoffOutput(output)
            }
            surfaceHost.addSubview(output)
        }
        setNeedsLayout()
    }

    private var surfaceHost: UIView {
        self
    }

    func updateReflection(
        height: CGFloat, topHeight: CGFloat = 0, leftWidth: CGFloat = 0, rightWidth: CGFloat = 0,
        previewCornerRadius: CGFloat = 0, lightAppearance: Bool = false, isActive: Bool = true
    ) {
    }

    func update(zoom: PlayerVideoZoom, aspectRatio: Double? = nil, fitsInsideSafeArea: Bool = false,
                needsPictureSubtitles: Bool = false) {
        let previousPicture = activePicture
        let reportedRatio = aspectRatio ?? engine?.videoAspectRatio
        picture.reconcile(sourceID: engine?.activePictureSourceID,
                          aspectRatio: engine?.isPlaybackPositionReady == true ? reportedRatio : nil)
        let ratio = picture.displayAspectRatio ?? reportedRatio
        let needsUpdate = self.fitsInsideSafeArea != fitsInsideSafeArea
            || self.aspectRatio != ratio || self.zoom != zoom || previousPicture != activePicture
        self.zoom = zoom
        self.aspectRatio = ratio
        self.fitsInsideSafeArea = fitsInsideSafeArea
        self.needsPictureSubtitles = needsPictureSubtitles
        updatePictureSampling()
        guard needsUpdate || fitBounds != resolvedFitBounds else { return }
        setNeedsLayout()
        layoutIfNeeded()
    }

    override func safeAreaInsetsDidChange() {
        super.safeAreaInsetsDidChange()
        setNeedsLayout()
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        // Another offscreen label may have claimed the output before this host
        // entered the window, even if its initial attachment was not deferred.
        if window != nil, defersOffscreenAttachment, let engine {
            attachOutput(engine.makeVideoOutputView())
        }
        updatePictureSampling()
        setNeedsLayout()
        subtitleViewport?.scheduleUpdate()
    }

    private var shouldSamplePicture: Bool {
        guard window != nil, !pictureSuspended, let engine, engine.supportsActivePictureAnalysis,
              surface?.superview === surfaceHost, needsPictureSubtitles || zoom.mode == .picture
        else { return false }
        return engine.nowPlayingPlayer?.isExternalPlaybackActive != true
    }

    private func updatePictureSampling() {
        guard shouldSamplePicture, let engine else { stopPictureSampling(); return }
        guard pictureTask == nil else { return }
        let id = ObjectIdentifier(engine)
        Self.pictureOwners[id]?.view?.stopPictureSampling()
        let token = UUID()
        Self.pictureOwners[id] = PictureOwner(self, token: token)
        pictureToken = token
        pictureTask = Task { @MainActor [weak self] in
            while !Task.isCancelled {
                guard await self?.samplePicture(token: token) == true else { return }
                do { try await Task.sleep(for: .milliseconds(500)) }
                catch { return }
            }
        }
    }

    private func samplePicture(token: UUID) async -> Bool {
        guard shouldSamplePicture, let engine else { stopPictureSampling(); return false }
        updatePicturePresentation()
        // Keep the host and framing alive without sampling transitional seek/buffer output.
        guard engine.isPlaybackPositionReady else { return true }
        let sourceID = engine.activePictureSourceID
        let result = await engine.sampleActivePicture()
        guard !Task.isCancelled, pictureToken == token, self.engine === engine else { return false }
        guard shouldSamplePicture else { stopPictureSampling(); return false }
        guard sourceID == engine.activePictureSourceID, engine.isPlaybackPositionReady else {
            updatePicturePresentation()
            return true
        }
        updatePicturePresentation(result)
        return true
    }

    private func updatePicturePresentation(_ result: VideoActivePictureState? = nil) {
        let previous = activePicture
        let sourceID = engine?.activePictureSourceID
        let ratio = engine?.isPlaybackPositionReady == true ? engine?.videoAspectRatio : nil
        if let result {
            picture.receive(result, sourceID: sourceID, aspectRatio: ratio)
        } else {
            picture.reconcile(sourceID: sourceID, aspectRatio: ratio)
        }
        if activePicture != previous {
            setNeedsLayout()
            layoutIfNeeded()
        }
    }

    private func stopPictureSampling() {
        guard pictureTask != nil || activePicture != nil else { return }
        let ownershipToken = pictureToken
        pictureToken = UUID()
        pictureTask?.cancel()
        pictureTask = nil
        if let engine, Self.pictureOwners[ObjectIdentifier(engine)]?.token == ownershipToken {
            Self.pictureOwners.removeValue(forKey: ObjectIdentifier(engine))
            engine.stopActivePictureAnalysis()
        }
        if activePicture != nil {
            picture = VideoActivePicturePresentation()
            setNeedsLayout()
            subtitleViewport?.scheduleUpdate()
        }
    }


    private var resolvedFitBounds: CGRect? {
        return nil
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        if let output = pendingHandoffOutput, output.superview is VideoPresentationHandoff {
            attachOutput(output)
        } else {
            pendingHandoffOutput = nil
        }
        picture.reconcile(sourceID: engine?.activePictureSourceID,
                          aspectRatio: engine?.isPlaybackPositionReady == true ? engine?.videoAspectRatio : nil)
        aspectRatio = picture.displayAspectRatio ?? engine?.videoAspectRatio
        fitBounds = resolvedFitBounds
        guard let surface, surface.superview === surfaceHost else { return }
        layoutSurface(surface)
        subtitleViewport?.scheduleUpdate()
        if window != nil, !bounds.isEmpty, let handoff = presentationHandoff {
            presentationHandoff = nil
            handoff.complete()
        }
    }

    private func layoutSurface(_ surface: UIView) {
        let contentBounds = CGRect(origin: .zero, size: bounds.size)
        let center = zoom.surfaceCenter(in: bounds, fitBounds: fitBounds, aspectRatio: aspectRatio, activePicture: activePicture)
        let scale = zoom.scaleFactors(in: bounds, aspectRatio: aspectRatio, fitBounds: fitBounds,
                                      activePicture: activePicture)
        let transform = CGAffineTransform(scaleX: scale.dx, y: scale.dy)
        if surface.bounds != contentBounds || surface.center != center || surface.transform != transform {
            UIView.performWithoutAnimation {
                surface.transform = .identity
                surface.bounds = contentBounds
                surface.center = center
                surface.transform = transform
                surface.layoutIfNeeded()
            }
        }
    }

    fileprivate func prepareHandoffOutput(_ output: UIView) {
        aspectRatio = engine?.videoAspectRatio
        fitBounds = resolvedFitBounds
        layoutSurface(output)
    }


    var videoRect: CGRect? {
        zoom.videoRect(in: bounds, aspectRatio: aspectRatio, fitBounds: fitBounds,
                       activePicture: activePicture)
    }
    var activePictureRect: CGRect? {
        videoRect.map { VideoActivePictureGeometry.map(activePicture, into: $0).intersection(bounds) }
    }
    var sourceAspectRatio: Double? { aspectRatio }
}

/// Shares the rendered picture with a separately laid-out subtitle overlay,
/// without moving ordinary captions or assuming both views have the same origin.
@MainActor
@Observable
final class VideoSubtitleViewport {
    private(set) var videoRect: CGRect?
    private(set) var activePictureRect: CGRect?
    @ObservationIgnored private weak var videoView: VideoPresentationView?
    @ObservationIgnored private weak var subtitleView: UIView?
    @ObservationIgnored private var updateScheduled = false

    func attachVideoView(_ view: VideoPresentationView) {
        videoView = view
        scheduleUpdate()
    }

    func attachSubtitleView(_ view: UIView) {
        subtitleView = view
        scheduleUpdate()
    }

    func scheduleUpdate() {
        guard !updateScheduled else { return }
        updateScheduled = true
        // Representable updates/layout must not synchronously publish into
        // the SwiftUI graph that is currently placing these views.
        Task { @MainActor [weak self] in
            guard let self else { return }
            self.updateScheduled = false
            let rect: CGRect?
            let activeRect: CGRect?
            if let videoView = self.videoView, let subtitleView = self.subtitleView,
               let window = videoView.window, subtitleView.window === window {
                rect = videoView.videoRect.map { videoView.convert($0, to: subtitleView) }
                activeRect = videoView.activePictureRect.map { videoView.convert($0, to: subtitleView) }
            } else {
                rect = nil
                activeRect = nil
            }
            if self.videoRect != rect { self.videoRect = rect }
            if self.activePictureRect != activeRect { self.activePictureRect = activeRect }
        }
    }
}
#endif
