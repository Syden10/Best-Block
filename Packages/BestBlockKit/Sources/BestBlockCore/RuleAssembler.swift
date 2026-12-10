import Foundation

/// Builds the JSON each content blocker serves from the compiled sections and the user's
/// settings, and asks Safari to reload only the blockers whose output changed.
///
/// A blocker's output is its enabled sections in order. After each run of sections that
/// share a per-site category comes one `ignore-previous-rules` rule for the sites where
/// that category is off: it cancels every earlier rule of the blocker on those sites,
/// so later sections stay active. No JSON is parsed: sections are copied as bytes, which
/// keeps this fast enough to run from the toolbar popup's native handler.
public enum RuleAssembler {
    /// Safari refuses an empty rule list, so a blocker with nothing to do serves this rule.
    public static let noOpRulesJSON =
        #"[{"trigger":{"url-filter":".*","if-domain":["*bestblock.invalid"]},"action":{"type":"ignore-previous-rules"}}]"#

    /// Switches off every earlier rule of the same blocker on `domains` and their subdomains.
    /// Domains are spliced into JSON as text, so anything not in normalized form (only
    /// `a-z 0-9 . -`) is left out: settings are validated on load, this is the last line.
    public static func exceptionRule(domains: [String]) -> String? {
        let safe = domains.filter(Domain.isNormalized)
        guard !safe.isEmpty else { return nil }
        let list = safe.map { "\"*\($0)\"" }.joined(separator: ",")
        return #"{"trigger":{"url-filter":".*","if-domain":[\#(list)]},"action":{"type":"ignore-previous-rules"}}"#
    }

    /// The JSON `blocker` should serve for `state`.
    public static func activeJSON(for blocker: ContentBlocker, state: ProtectionState) -> Data {
        let sections = blocker.sections.filter { state.isCategoryEnabled($0.category) }
        var output = Data("[".utf8)
        var isEmpty = true

        func append<Bytes: Sequence>(_ bytes: Bytes) where Bytes.Element == UInt8 {
            if !isEmpty { output.append(UInt8(ascii: ",")) }
            output.append(contentsOf: bytes)
            isEmpty = false
        }

        for (index, section) in sections.enumerated() {
            if let data = try? Data(contentsOf: section.rulesURL, options: .mappedIfSafe),
               let body = arrayBody(data) {
                append(body)
            }
            // Exceptions go after the last section of a per-site category.
            let site = section.category.siteCategory
            let nextSite = sections.dropFirst(index + 1).first?.category.siteCategory
            guard !isEmpty, nextSite != site else { continue }
            let domains = state.exceptionDomains(for: site)
            if let rule = exceptionRule(domains: domains) { append(rule.utf8) }
        }

        guard !isEmpty else { return Data(noOpRulesJSON.utf8) }
        output.append(UInt8(ascii: "]"))
        return output
    }

    /// The bytes between a JSON array's brackets, or nil if the array is empty or malformed.
    static func arrayBody(_ data: Data) -> Data.SubSequence? {
        guard let open = data.firstIndex(of: UInt8(ascii: "[")),
              let close = data.lastIndex(of: UInt8(ascii: "]")), open < close
        else { return nil }
        let body = data[data.index(after: open)..<close]
        let isBlank = body.allSatisfy { $0 == 0x20 || $0 == 0x0A || $0 == 0x0D || $0 == 0x09 }
        return isBlank ? nil : body
    }

    /// Everything that affects a blocker's output. Unchanged signature → no reload needed.
    static func signature(for blocker: ContentBlocker, state: ProtectionState) -> String {
        blocker.sections.map { section in
            guard state.isCategoryEnabled(section.category) else { return "-" }
            let modified = (try? section.rulesURL.resourceValues(forKeys: [.contentModificationDateKey]))?
                .contentModificationDate?.timeIntervalSince1970 ?? 0
            let domains = state.exceptionDomains(for: section.category).joined(separator: ",")
            return "\(modified)|\(domains)"
        }.joined(separator: ";")
    }

    private static var signaturesURL: URL { BestBlock.directory("rules").appendingPathComponent("applied-v3.json") }

    /// Deletes files earlier versions left in the shared container (old rule layouts, the
    /// removed Advanced extension's engine), keeping only what the current layout uses.
    public static func removeObsoleteFiles() {
        let fm = FileManager.default
        let rules = BestBlock.directory("rules")
        let keep = Set(RuleSection.allCases.map(\.rulesURL.lastPathComponent)
            + ContentBlocker.allCases.map(\.activeRulesURL.lastPathComponent)
            + [signaturesURL.lastPathComponent, "stats.json"])
        for url in (try? fm.contentsOfDirectory(at: rules, includingPropertiesForKeys: nil)) ?? []
        where !keep.contains(url.lastPathComponent) {
            try? fm.removeItem(at: url)
        }
        try? fm.removeItem(at: BestBlock.containerURL.appendingPathComponent(".webext", isDirectory: true))
    }

    /// Writes the output of every blocker whose inputs changed and reloads it in Safari.
    /// Returns the blockers that were reloaded.
    @discardableResult
    public static func apply(state: ProtectionState = StateStore.load(), force: Bool = false) async -> [ContentBlocker] {
        var applied = (try? JSONDecoder().decode([String: String].self, from: Data(contentsOf: signaturesURL))) ?? [:]
        var changed: [(ContentBlocker, String)] = []

        for blocker in ContentBlocker.allCases {
            let signature = signature(for: blocker, state: state)
            guard force || applied[blocker.rawValue] != signature
                    || !FileManager.default.fileExists(atPath: blocker.activeRulesURL.path)
            else { continue }
            try? activeJSON(for: blocker, state: state).write(to: blocker.activeRulesURL, options: .atomic)
            changed.append((blocker, signature))
        }

        // Record a blocker as applied only after Safari reloaded it, so an interrupted run
        // (crash, quit) reloads it next time instead of leaving Safari with stale rules.
        for (blocker, signature) in changed {
            await blocker.reloadInSafari()
            applied[blocker.rawValue] = signature
            if let data = try? JSONEncoder().encode(applied) { try? data.write(to: signaturesURL, options: .atomic) }
        }
        return changed.map(\.0)
    }
}
