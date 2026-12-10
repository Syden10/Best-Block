import Foundation

/// A per-site exception: categories switched off on `domain` and its subdomains.
public struct SiteRule: Codable, Hashable, Sendable, Identifiable {
    public var domain: String
    public var disabledCategories: Set<FilterCategory>

    public var id: String { domain }

    public init(domain: String, disabledCategories: Set<FilterCategory>) {
        self.domain = domain
        self.disabledCategories = Set(disabledCategories.map(\.siteCategory))
    }

    /// Every category is off: the site is fully allowlisted.
    public var isAllowlisted: Bool { disabledCategories.isSuperset(of: FilterCategory.siteCategories) }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        // Domains end up inside Safari rule JSON: only accept ones that pass validation.
        guard let domain = Domain.normalize(try c.decode(String.self, forKey: .domain)) else {
            throw DecodingError.dataCorruptedError(forKey: .domain, in: c, debugDescription: "invalid domain")
        }
        self.init(domain: domain, disabledCategories: try c.decodeCategories(forKey: .disabledCategories))
    }
}

/// Everything the user can configure. Stored as JSON in the App Group so the app
/// and every extension see the same thing.
public struct ProtectionState: Codable, Equatable, Sendable {
    public var isEnabled: Bool = true
    public var disabledCategories: Set<FilterCategory> = []
    public var siteRules: [SiteRule] = []
    public var autoUpdateFilters: Bool = true
    public var lastFilterUpdate: Date?

    public init() {}

    /// Tolerant decoding: unknown categories (from older versions) are ignored and missing
    /// keys take their defaults, so an update never wipes the user's settings.
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        isEnabled = try c.decodeIfPresent(Bool.self, forKey: .isEnabled) ?? true
        disabledCategories = try c.decodeCategories(forKey: .disabledCategories)
        siteRules = (try c.decodeIfPresent([Lossy<SiteRule>].self, forKey: .siteRules) ?? []).compactMap(\.value)
        autoUpdateFilters = try c.decodeIfPresent(Bool.self, forKey: .autoUpdateFilters) ?? true
        lastFilterUpdate = try c.decodeIfPresent(Date.self, forKey: .lastFilterUpdate)
    }

    public func isCategoryEnabled(_ category: FilterCategory) -> Bool {
        isEnabled && !disabledCategories.contains(category)
    }

    public func rule(for domain: String) -> SiteRule? {
        siteRules.first { $0.domain == domain }
    }

    /// The most specific rule covering `host` (`www.news.example.com` is covered by `example.com`).
    public func rule(coveringHost host: String) -> SiteRule? {
        guard let host = Domain.normalize(host) else { return nil }
        return Domain.lookupChain(host).lazy.compactMap(rule(for:)).first
    }

    /// Whether `category` runs on `host`, given the global and per-site settings.
    public func isActive(_ category: FilterCategory, onHost host: String?) -> Bool {
        guard isCategoryEnabled(category) else { return false }
        guard let host, let rule = rule(coveringHost: host) else { return true }
        return !rule.disabledCategories.contains(category.siteCategory)
    }

    /// Sets the exceptions for one site, or removes them when `disabledCategories` is empty.
    public mutating func setSiteRule(domain: String, disabledCategories: Set<FilterCategory>) {
        siteRules.removeAll { $0.domain == domain }
        guard !disabledCategories.isEmpty else { return }
        siteRules.append(SiteRule(domain: domain, disabledCategories: disabledCategories))
        siteRules.sort { $0.domain < $1.domain }
    }

    public mutating func setCategory(_ category: FilterCategory, enabled: Bool) {
        if enabled { disabledCategories.remove(category) } else { disabledCategories.insert(category) }
    }

    /// Domains where `category` is switched off.
    public func exceptionDomains(for category: FilterCategory) -> [String] {
        let key = category.siteCategory
        return siteRules.filter { $0.disabledCategories.contains(key) }.map(\.domain).sorted()
    }
}

/// Decodes an array element, or nil if it is invalid, so one bad entry doesn't drop the rest.
private struct Lossy<Value: Decodable>: Decodable {
    let value: Value?
    init(from decoder: Decoder) throws { value = try? Value(from: decoder) }
}

private extension KeyedDecodingContainer {
    func decodeCategories(forKey key: Key) throws -> Set<FilterCategory> {
        let raw = try decodeIfPresent([String].self, forKey: key) ?? []
        return Set(raw.compactMap(FilterCategory.init(rawValue:)))
    }
}
