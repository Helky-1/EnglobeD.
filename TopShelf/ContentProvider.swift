import OSLog
import TVServices
#if DEBUG
import CryptoKit
#endif

/// Supplies content for the tvOS Top Shelf — the banner shown above the app
/// grid when Englobed is in the top row of the Home screen.
///
/// When the App Group shared container is unavailable (common under Signulous
/// enterprise signing), `content` is nil and tvOS shows the static brand
/// Top Shelf image — never an error dialog.
final class ContentProvider: TVTopShelfContentProvider {
    override func loadTopShelfContent(
        completionHandler: @escaping (TVTopShelfContent?) -> Void
    ) {
        let response = TopShelfContentBuilder.read()
        TopShelfContentBuilder.logFallbackIfNeeded(response)
        completionHandler(response.content)
        #if DEBUG
        record(response)
        #endif
    }

    #if DEBUG
    private func record(_ response: TopShelfContentBuilder.Response) {
        let log = Logger(subsystem: "com.englobed.tv", category: "top-shelf")
        let uid = geteuid()
        let tag = response.authorizationID.map {
            SHA256.hash(data: Data($0.uuidString.utf8)).prefix(8).map { String(format: "%02x", $0) }.joined()
        } ?? "-"
        let event = "uid=\(uid) pid=\(ProcessInfo.processInfo.processIdentifier) result=\(response.status.rawValue) selection=\(tag)"
        log.notice("Extension response: \(event, privacy: .public)")
        guard let directory = response.directory else { return }
        do {
            try Data(event.utf8).write(to: directory.appendingPathComponent("topshelf-last-response-\(uid)"), options: .atomic)
        } catch {
            log.error("Could not save the Top Shelf extension response diagnostic.")
        }
    }
    #endif
}
