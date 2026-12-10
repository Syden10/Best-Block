import Foundation

/// What the user switches on and off.
public enum FilterCategory: String, Codable, CaseIterable, Sendable, Identifiable, Comparable {
    case ads
    case annoyances
    case privacy
    case security
    case youtube

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .ads: "Ads"
        case .annoyances: "Annoyances"
        case .privacy: "Trackers"
        case .security: "Malware & Phishing"
        case .youtube: "YouTube Ads"
        }
    }

    public var subtitle: String {
        switch self {
        case .ads: "Banners, pop-ups and video ads"
        case .annoyances: "Cookie banners, newsletter pop-ups, social widgets"
        case .privacy: "Analytics, fingerprinting and tracking pixels"
        case .security: "Known malware, scam and phishing sites"
        case .youtube: "Ads on YouTube and embedded YouTube videos"
        }
    }

    public var symbol: String {
        switch self {
        case .ads: "rectangle.slash"
        case .annoyances: "hand.raised"
        case .privacy: "eye.slash"
        case .security: "exclamationmark.shield"
        case .youtube: "play.rectangle"
        }
    }

    /// The category a per-site exception for this one is stored under. Annoyance rules live
    /// in the same blocker as ad rules, and a site exception can only switch off a blocker's
    /// rules in order (see `RuleAssembler`), so per site they're controlled together.
    public var siteCategory: FilterCategory { self == .annoyances ? .ads : self }

    /// Categories that can be switched off for a single site.
    public static let siteCategories: [FilterCategory] = allCases.filter { $0.siteCategory == $0 }

    /// Title for the per-site switch.
    public var siteTitle: String { self == .ads ? "Ads & Annoyances" : title }

    private var order: Int { Self.allCases.firstIndex(of: self)! }
    public static func < (lhs: Self, rhs: Self) -> Bool { lhs.order < rhs.order }
}
