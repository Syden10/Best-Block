import BestBlockCore
@preconcurrency import ContentBlockerConverter
import Foundation

/// Converts filter lists (AdGuard/ABP syntax) into Safari content-blocker JSON with AdGuard's
/// SafariConverterLib. Runs in the host app: converting a large list needs more memory than
/// an extension is allowed.
public struct RuleCompiler: Sendable {
    /// Safari's limit per content blocker, minus room for the per-site exception rules.
    static let rulesPerBlocker = 150_000 - RuleSection.allCases.count

    /// Conversions running at once. Each needs ~150 MB at peak, so this bounds memory while
    /// still using two cores. iOS background refresh has much less room: use `background`.
    public static let foreground = 2
    public static let background = 1

    public let store: FilterListStore
    public let safariVersion: SafariVersion
    public let maxConcurrentConversions: Int

    public init(store: FilterListStore, safariVersion: SafariVersion = .autodetect(),
                maxConcurrentConversions: Int = RuleCompiler.foreground) {
        self.store = store
        self.safariVersion = safariVersion
        self.maxConcurrentConversions = max(1, maxConcurrentConversions)
    }

    /// Converts `sections` (all by default), then applies the result to Safari.
    /// A section's later siblings in the same category are recompiled too, since they skip
    /// whatever it already blocks.
    @discardableResult
    public func compile(_ sections: Set<RuleSection> = Set(RuleSection.allCases),
                        progress: RulesProgressHandler? = nil) async -> CompileStats {
        let targets = RuleSection.allCases.filter { section in
            sections.contains { $0 == section || ($0.category == section.category && $0.isBefore(section)) }
        }
        var stats = CompileStats.load()
        // Taken before converting: a list that changes meanwhile leaves the section stale.
        let inputs = Dictionary(uniqueKeysWithValues: targets.map { ($0, store.fingerprint(of: $0)) })

        await progress?(.converting(done: 0, of: targets.count))
        await withTaskGroup(of: (RuleSection, Int).self) { group in
            var pending = targets[...]
            var converted = 0
            for _ in 0..<maxConcurrentConversions {
                guard let section = pending.popFirst() else { break }
                group.addTask { (section, compileSection(section)) }
            }
            for await (section, count) in group {
                stats.sectionRules[section.rawValue] = count
                stats.inputs[section.rawValue] = inputs[section]
                // Saved per section, so work already done survives if the app is stopped mid-compile.
                stats.save()
                converted += 1
                await progress?(.converting(done: converted, of: targets.count))
                if let next = pending.popFirst() {
                    group.addTask { (next, compileSection(next)) }
                }
            }
        }

        for blocker in ContentBlocker.allCases {
            stats.discarded.merge(enforceLimit(blocker, stats: &stats)) { $1 }
        }
        stats.compiledAt = Date()
        stats.save()

        await RuleAssembler.apply(progress: progress)
        return stats
    }

    /// Compiles the sections that are missing (first launch) or stale (new lists since their last
    /// compile), otherwise just applies current settings.
    public func compileIfNeeded(progress: RulesProgressHandler? = nil) async {
        RuleAssembler.removeObsoleteFiles()
        store.removeObsoleteLists()
        let stale = staleSections()
        if stale.isEmpty {
            await RuleAssembler.apply(progress: progress)
        } else {
            await compile(stale, progress: progress)
        }
    }

    /// Sections with no compiled rules, or compiled from other list files than there are now.
    public func staleSections() -> Set<RuleSection> {
        let inputs = CompileStats.load().inputs
        return Set(RuleSection.allCases.filter { section in
            !FileManager.default.fileExists(atPath: section.rulesURL.path)
                || inputs[section.rawValue] != store.fingerprint(of: section)
        })
    }

    /// Converts one section and writes its JSON. Returns the number of Safari rules.
    func compileSection(_ section: RuleSection) -> Int {
        let result = convert(section)
        try? Data(result.safariRulesJSON.utf8).write(to: section.rulesURL, options: .atomic)
        return result.safariRulesCount
    }

    public func convert(_ section: RuleSection) -> ConversionResult {
        let earlier = RuleSection.allCases.filter { $0.category == section.category && $0.isBefore(section) }
        let alreadyBlocked = RuleOptimizer.blockedDomains(earlier.flatMap(lines))
        let rules = RuleOptimizer.optimize(lines(of: section), alreadyBlocked: alreadyBlocked)
        return ContentBlockerConverter().convertArray(
            rules: rules.map(String.init),
            safariVersion: safariVersion,
            advancedBlocking: false
        )
    }

    private func lines(of section: RuleSection) -> [Substring] {
        let own = store.sources(for: section).flatMap { store.text(of: $0).split(whereSeparator: \.isNewline) }
        switch section {
        case .cookies: return CookieRules.adapt(own)
        // Cookie lists also allow things the ad and annoyance lists block. Their own section comes
        // first, where an exception can't reach those rules, so repeat the exceptions here.
        case .annoyances: return own + CookieRules.exceptions(in: lines(of: .cookies))
        default: return own
        }
    }

    /// Lists grow over time. If a blocker's sections add up to more than Safari accepts, drop
    /// blocking rules from the end of its last section. Exception rules are always kept:
    /// dropping one would block something the list explicitly allows.
    /// Returns the number dropped per section.
    private func enforceLimit(_ blocker: ContentBlocker, stats: inout CompileStats) -> [String: Int] {
        let excess = stats.rules(in: blocker) - Self.rulesPerBlocker
        guard excess > 0, let last = blocker.sections.last,
              let data = try? Data(contentsOf: last.rulesURL),
              var rules = (try? JSONSerialization.jsonObject(with: data)) as? [Any]
        else { return [:] }
        var dropped = 0
        for index in rules.indices.reversed() where dropped < excess {
            let action = (rules[index] as? [String: Any])?["action"] as? [String: Any]
            guard action?["type"] as? String != "ignore-previous-rules" else { continue }
            rules.remove(at: index)
            dropped += 1
        }
        if let trimmed = try? JSONSerialization.data(withJSONObject: rules) {
            try? trimmed.write(to: last.rulesURL, options: .atomic)
        }
        stats.sectionRules[last.rawValue] = rules.count
        return [last.rawValue: dropped]
    }
}

private extension RuleSection {
    func isBefore(_ other: RuleSection) -> Bool {
        Self.allCases.firstIndex(of: self)! < Self.allCases.firstIndex(of: other)!
    }
}
