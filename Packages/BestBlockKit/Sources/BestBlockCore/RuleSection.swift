import Foundation

/// A group of filter lists converted together into one block of Safari rules.
/// A blocker serves its sections in order, each followed by its per-site exceptions.
public enum RuleSection: String, Codable, CaseIterable, Sendable {
    case ads
    case annoyances
    case trackers
    /// EasyPrivacy, minus what `trackers` already blocks. Lives in the Security blocker
    /// because the Privacy blocker is full (Safari allows 150k rules per blocker).
    case trackersExtra
    case malware

    public var category: FilterCategory {
        switch self {
        case .ads: .ads
        case .annoyances: .annoyances
        case .trackers, .trackersExtra: .privacy
        case .malware: .security
        }
    }

    public var blocker: ContentBlocker {
        switch self {
        case .ads, .annoyances: .ads
        case .trackers: .privacy
        case .trackersExtra, .malware: .security
        }
    }

    /// Converted rules (a JSON array). Written by the compiler.
    public var rulesURL: URL {
        BestBlock.directory("rules").appendingPathComponent("section-\(rawValue).json")
    }
}
