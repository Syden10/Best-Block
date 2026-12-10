import Foundation
import OSLog
import SafariServices

/// Talking to Safari about a content blocker. Every call starts on one serial queue:
/// SafariServices crashes ("unrecognized selector sent to _NSXPCDistantObject") when two
/// threads call into `SFContentBlockerManager` at once.
extension ContentBlocker {
    private static let safariQueue = DispatchQueue(label: "\(BestBlock.bundlePrefix).safari")
    private static let log = Logger(subsystem: BestBlock.bundlePrefix, category: "ContentBlocker")

    /// Asks Safari to load this blocker's current `activeRulesURL`.
    public func reloadInSafari() async {
        await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
            Self.safariQueue.async {
                SFContentBlockerManager.reloadContentBlocker(withIdentifier: identifier) { error in
                    if let error {
                        Self.log.error("Reloading \(rawValue, privacy: .public) failed: \(error.localizedDescription, privacy: .public)")
                    }
                    continuation.resume()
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
