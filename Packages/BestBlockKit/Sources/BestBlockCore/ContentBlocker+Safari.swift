import Foundation
import OSLog
import SafariServices

/// Talking to Safari about a content blocker. Every call starts on one serial queue:
/// SafariServices crashes ("unrecognized selector sent to _NSXPCDistantObject") when two
/// threads call into `SFContentBlockerManager` at once.
extension ContentBlocker {
    private static let safariQueue = DispatchQueue(label: "\(BestBlock.bundlePrefix).safari")
    private static let log = Logger(subsystem: BestBlock.bundlePrefix, category: "ContentBlocker")

    /// Asks Safari to load this blocker's current `activeRulesURL`. Returns whether Safari took it:
    /// on failure it keeps serving the rules it had. Only the call itself goes through the queue,
    /// so reloads of different blockers can run in Safari at the same time.
    @discardableResult
    public func reloadInSafari() async -> Bool {
        let start = ContinuousClock.now
        return await withCheckedContinuation { continuation in
            Self.safariQueue.async {
                SFContentBlockerManager.reloadContentBlocker(withIdentifier: identifier) { error in
                    let seconds = (ContinuousClock.now - start) / .seconds(1)
                    if let error {
                        Self.log.error("Reloading \(rawValue, privacy: .public) failed after \(seconds, format: .fixed(precision: 1)) s: \(error.localizedDescription, privacy: .public)")
                    } else {
                        Self.log.notice("Reloaded \(rawValue, privacy: .public) in \(seconds, format: .fixed(precision: 1)) s")
                    }
                    continuation.resume(returning: error == nil)
                }
            }
        }
    }

    /// Whether the user switched this blocker on in Safari settings.
    public func isEnabledInSafari() async -> Bool {
        await withCheckedContinuation { continuation in
            Self.safariQueue.async {
                SFContentBlockerManager.getStateOfContentBlocker(withIdentifier: identifier) { state, _ in
                    continuation.resume(returning: state?.isEnabled ?? false)
                }
            }
        }
    }
}
