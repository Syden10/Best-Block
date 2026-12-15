import BestBlockCore
import Foundation
import SafariServices

/// Asks Safari which Best Block extensions are on, and opens its settings on them.
enum SafariSettings {
    /// Whether each content blocker is on. Each check is an XPC round trip to Safari, so they
    /// run at once.
    static func blockerStates() async -> [ContentBlocker: Bool] {
        await withTaskGroup(of: (ContentBlocker, Bool).self) { group in
            for blocker in ContentBlocker.allCases {
                group.addTask { (blocker, await blocker.isEnabledInSafari()) }
            }
            var result: [ContentBlocker: Bool] = [:]
            for await (blocker, isEnabled) in group { result[blocker] = isEnabled }
            return result
        }
    }

    /// Whether the web extension is on. nil = can't be detected (iOS before 26.2) or the check failed.
    static func isWebExtensionEnabled() async -> Bool? {
        // The SDK marks the callback variant main-actor-only (NS_SWIFT_UI_ACTOR), but Safari
        // calls it on an XPC thread, so any Swift closure passed to it traps at runtime.
        // The compiler-generated async variant only resumes a continuation, so it is safe.
        #if os(macOS)
        return (try? await SFSafariExtensionManager.stateOfSafariExtension(withIdentifier: BestBlock.webExtensionID))?.isEnabled ?? false
        #else
        guard #available(iOS 26.2, *) else { return nil }
        return (try? await SFSafariExtensionManager.stateOfExtension(withIdentifier: BestBlock.webExtensionID))?.isEnabled
        #endif
    }

    /// Whether the app can open Safari's extension settings itself: every Mac, iOS 26.2 and later.
    static var canOpen: Bool {
        #if os(macOS)
        return true
        #else
        if #available(iOS 26.2, *) { return true }
        return false
        #endif
    }

    /// Opens Safari's settings on these extensions. iOS shows one extension's page, or Safari's
    /// Extensions list with several highlighted; the Mac shows the first.
    static func open(_ ids: [String]) {
        #if os(macOS)
        if let id = ids.first { SFSafariApplication.showPreferencesForExtension(withIdentifier: id) { _ in } }
        #else
        if #available(iOS 26.2, *) {
            Task { try? await SFSafariSettings.openExtensionsSettings(forIdentifiers: ids) }
        }
        #endif
    }
}
