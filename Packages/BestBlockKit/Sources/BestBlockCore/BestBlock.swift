import Foundation

/// App-wide identifiers shared by the app and every extension.
public enum BestBlock {
    public static let teamID = "AUNL75J8NG"
    public static let bundlePrefix = "com.nicovazquez.BestBlock"

    /// App Group shared by the app and all extensions.
    /// macOS uses the team-prefixed form (works without a provisioning profile),
    /// iOS requires the `group.` form.
    public static var appGroup: String {
        #if os(macOS)
        return "\(teamID).\(bundlePrefix)"
        #else
        return "group.\(bundlePrefix)"
        #endif
    }

    public static let webExtensionID = "\(bundlePrefix).WebExtension"

    /// Darwin notification posted whenever shared state changes in any process.
    public static let stateChangedNotification = "\(bundlePrefix).stateChanged"

    /// Root of the shared App Group container. Falls back to a temp dir when the
    /// entitlement is missing (unit tests), so nothing crashes.
    public static var containerURL: URL {
        if let override = containerOverride {
            try? FileManager.default.createDirectory(at: override, withIntermediateDirectories: true)
            return override
        }
        return sharedContainer
    }

    /// Looked up once per process: every rule, list and settings path starts here, many times per
    /// settings change, and each lookup is a call into the system.
    private static let sharedContainer: URL = {
        if let url = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroup) {
            return url
        }
        let fallback = FileManager.default.temporaryDirectory.appendingPathComponent("BestBlockContainer", isDirectory: true)
        try? FileManager.default.createDirectory(at: fallback, withIntermediateDirectories: true)
        return fallback
    }()

    /// Lets tests point the shared container at a scratch directory.
    nonisolated(unsafe) public static var containerOverride: URL?

    /// A file's last modification, or nil if it doesn't exist.
    public static func modificationDate(of url: URL) -> Date? {
        (try? url.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate
    }

    public static func directory(_ name: String) -> URL {
        let url = containerURL.appendingPathComponent(name, isDirectory: true)
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }
}
