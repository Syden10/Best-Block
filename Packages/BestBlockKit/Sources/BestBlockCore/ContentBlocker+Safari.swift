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
    /// on failure it keeps serving the rules it had.
    @discardableResult
    public func reloadInSafari() async -> Bool {
        await Self.retryingInterrupted { await reloadOnce() }
    }

    /// A reload fails when a connection drops midway: Safari's to the extension, when one reload
    /// follows another closely, or the app's to Safari, when iOS suspends the app during it. Asking
    /// again a moment later works. Any other error would only repeat, so it isn't retried.
    static func retryingInterrupted(waits: [Duration] = [.seconds(1), .seconds(3)],
                                    _ reload: () async -> (any Error)?) async -> Bool {
        for wait in waits {
            guard let error = await reload() else { return true }
            guard isInterrupted(error) else { return false }
            try? await Task.sleep(for: wait)
        }
        return await reload() == nil
    }

    private static func isInterrupted(_ error: any Error) -> Bool {
        let error = error as NSError
        switch error.domain {
        // `SFError.loadingInterrupted`, by number: the Mac's SDK doesn't have the Swift type.
        case "SFErrorDomain": return error.code == 3
        case NSCocoaErrorDomain: return [NSXPCConnectionInterrupted, NSXPCConnectionInvalid].contains(error.code)
        default: return false
        }
    }

    /// One reload; returns Safari's error, if any. Only the call itself goes through the queue, so
    /// reloads of different blockers can run in Safari at the same time.
    private func reloadOnce() async -> (any Error)? {
        let start = ContinuousClock.now
        return await withCheckedContinuation { continuation in
            Self.safariQueue.async {
                SFContentBlockerManager.reloadContentBlocker(withIdentifier: identifier) { error in
                    let seconds = (ContinuousClock.now - start) / .seconds(1)
                    if let error {
                        Self.log.error("Reloading \(rawValue, privacy: .public) failed after \(seconds, format: .fixed(precision: 1)) s: \((error as NSError).domain, privacy: .public) \((error as NSError).code): \(error.localizedDescription, privacy: .public)")
                    } else {
                        Self.log.notice("Reloaded \(rawValue, privacy: .public) in \(seconds, format: .fixed(precision: 1)) s")
                    }
                    continuation.resume(returning: error)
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
