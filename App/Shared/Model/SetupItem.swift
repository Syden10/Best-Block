import BestBlockCore

/// One of Best Block's Safari extensions, as the setup screens list it.
struct SetupItem: Identifiable, Hashable {
    let id: String
    let name: String
    let detail: String
    /// nil = unknown (iOS before 26.2 can't report web extension state).
    let isEnabled: Bool?
}

extension ContentBlocker {
    var setupDetail: String {
        switch self {
        case .ads: "Ads, pop-ups and annoyances"
        case .privacy: "Trackers and analytics"
        case .security: "Malware, phishing and more trackers"
        }
    }
}
