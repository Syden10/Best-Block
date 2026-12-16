import Foundation

/// One Safari content-blocker extension.
public enum ContentBlocker: String, Codable, CaseIterable, Sendable, Identifiable {
    case ads, privacy, security

    public var id: String { rawValue }

    /// Bundle identifier of the extension, as in project.yml. One component after the app's
    /// identifier: App Store validation rejects an extension identifier with more.
    public var identifier: String {
        "\(BestBlock.bundlePrefix).Blocker\(rawValue.prefix(1).uppercased())\(rawValue.dropFirst())"
    }

    /// Name shown in Safari's extension list.
    public var displayName: String {
        switch self {
        case .ads: "Best Block Ads"
        case .privacy: "Best Block Privacy"
        case .security: "Best Block Security"
        }
    }

    /// Sections served by this blocker, in order.
    public var sections: [RuleSection] { RuleSection.allCases.filter { $0.blocker == self } }

    /// What Safari loads: enabled sections plus per-site exceptions, or a no-op rule.
    public var activeRulesURL: URL {
        BestBlock.directory("rules").appendingPathComponent("active-\(rawValue).json")
    }
}
