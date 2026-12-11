enum MobilePlaybackDisplaySleepPolicy {
    static func shouldStayAwake(
        playbackActive: Bool, isVisible: Bool, sceneIsActive: Bool
    ) -> Bool {
        playbackActive && isVisible && sceneIsActive
    }
}

