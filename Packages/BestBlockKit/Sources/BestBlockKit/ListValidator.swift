import Foundation

/// Checks a downloaded filter list before it replaces the copy in use. Lists come from third
/// parties, so a compromised or broken source must not be able to:
///
/// - **blank the web or switch off a blocker** with one broad rule: blocking, hiding or allowing
///   everything (`*`, `|https://`, `##body`, `@@*$document`) without limiting it to some sites;
/// - **swap the list** for something else: rule count halving or more than doubling;
/// - **quietly allowlist sites**: exception rules (`@@`) more than doubling. Exceptions cancel
///   every other list's rules in the same content blocker, malware lists included.
///
/// It can't catch a few targeted changes (one malware domain removed); nothing short of trusting
/// the source can. A rejected list keeps the previous copy until a later download passes.
enum ListValidator {
    enum Problem: Error, Equatable, CustomStringConvertible {
        case notAFilterList
        case tooLarge(bytes: Int)
        case broadRule(String)
        case ruleCountChanged(from: Int, to: Int)
        case exceptionsGrew(from: Int, to: Int)

        var description: String {
            switch self {
            case .notAFilterList: "not a filter list (HTML or not UTF-8)"
            case .tooLarge(let bytes): "too large (\(bytes) bytes)"
            case .broadRule(let rule): "rule applies to every site: \(rule)"
            case .ruleCountChanged(let from, let to): "rule count changed from \(from) to \(to)"
            case .exceptionsGrew(let from, let to): "exception rules grew from \(from) to \(to)"
            }
        }
    }

    /// Rules and exception rules in a list.
    struct Counts: Equatable {
        var rules = 0
        var exceptions = 0
    }

    /// Largest list accepted (the biggest real list is ~4 MB).
    static let maxListSize = 32 * 1024 * 1024

    /// Returns why `data` must not replace the current list, or nil if it may.
    /// - Parameter baselines: copies already trusted (current download, bundled list). The new
    ///   list's size must be plausible next to at least one; with none, only the content is checked.
    static func problem(with data: Data, baselines: [Data]) -> Problem? {
        guard data.count <= maxListSize else { return .tooLarge(bytes: data.count) }
        guard data.count > 64, let text = String(data: data, encoding: .utf8),
              !text.prefix(2048).lowercased().contains("<html")
        else { return .notAFilterList }

        let new: Counts
        switch scan(text) {
        case .failure(let problem): return problem
        case .success(let counts): new = counts
        }

        let old = baselines.compactMap { String(data: $0, encoding: .utf8) }.map { (try? scan($0).get()) ?? Counts() }
        guard !old.isEmpty else { return nil }
        let problems = old.map { changeProblem(from: $0, to: new) }
        return problems.contains(nil) ? nil : problems.first!
    }

    /// Counts rules, stopping at the first rule that applies to every site.
    static func scan(_ text: String) -> Result<Counts, Problem> {
        var counts = Counts()
        for raw in text.split(whereSeparator: \.isNewline) {
            let line = raw.trimmingCharacters(in: .whitespaces)[...]
            guard let first = line.first, first != "!", first != "[", !line.hasPrefix("# ") else { continue }
            counts.rules += 1
            if line.hasPrefix("@@") { counts.exceptions += 1 }
            if isBroad(line) { return .failure(.broadRule(String(line.prefix(200)))) }
        }
        return .success(counts)
    }

    /// Lists change a little every day. Halving, doubling, or a flood of exceptions means the
    /// source is serving something else. Small lists get absolute slack.
    static func changeProblem(from old: Counts, to new: Counts) -> Problem? {
        if new.rules < old.rules / 2 || new.rules > old.rules * 2 + 1_000 {
            return .ruleCountChanged(from: old.rules, to: new.rules)
        }
        if new.exceptions > old.exceptions * 2 + 200 {
            return .exceptionsGrew(from: old.exceptions, to: new.exceptions)
        }
        return nil
    }

    // MARK: - Broad rules

    /// Whether `line` blocks, hides or allows everything, on every site.
    static func isBroad(_ line: Substring) -> Bool {
        if let cosmetic = cosmeticParts(line) {
            // Element hiding (and CSS injection) on every site, aimed at the whole page.
            guard cosmetic.domains.isEmpty, ["##", "#?#", "#$#"].contains(cosmetic.marker) else { return false }
            let selector = cosmetic.body.prefix { $0 != "{" }
                .split(whereSeparator: \.isWhitespace).joined(separator: " ")
            return broadSelectors.contains(selector)
        }

        let body = line.hasPrefix("@@") ? line.dropFirst(2) : line
        let (pattern, options) = splitOptions(body)
        if options.contains(where: scopingOptions.contains) { return false }

        if pattern.count > 2, pattern.hasPrefix("/"), pattern.hasSuffix("/") {
            // A regular expression: broad if almost nothing is left once "any URL" parts go.
            var core = String(pattern.dropFirst().dropLast())
            for token in [#"\/"#, ".*", ".+", "https?", "http", "^", "$", ":", "|", "/", "?", "."] {
                core = core.replacingOccurrences(of: token, with: "")
            }
            return core.count < 3
        }
        return strippingAnchors(pattern).isEmpty
    }

    /// Selectors that match the page itself or every element.
    private static let broadSelectors: Set<String> = [
        "html", "body", ":root", "*", "html *", "body *", "html > body", "html > *", "body > *",
    ]

    /// Options that make even an empty pattern acceptable:
    /// - limit the rule to some sites, addresses or request kinds (`*$ping,third-party` in EasyPrivacy);
    /// - change requests instead of blocking them (AdGuard's `/.*/$permissions=…` turns off ad-tracking
    ///   browser features on every page). Safari content blockers can't apply these anyway;
    /// - `badfilter`, which disables another rule.
    private static let scopingOptions: Set<Substring> = [
        "domain", "from", "to", "ipaddress", "ping", "beacon", "badfilter",
        "permissions", "csp", "removeparam", "removeheader", "header", "cookie", "stealth", "jsonprune", "hls", "referrerpolicy",
    ]

    /// Splits `domains##selector` style rules. nil for network rules.
    private static func cosmeticParts(_ line: Substring) -> (domains: Substring, marker: Substring, body: Substring)? {
        var start = line.startIndex
        while let hash = line[start...].firstIndex(of: "#") {
            var end = line.index(after: hash)
            if end < line.endIndex, line[end] == "@" { end = line.index(after: end) }
            if end < line.endIndex, "?$%".contains(line[end]) { end = line.index(after: end) }
            if end < line.endIndex, line[end] == "#" {
                return (line[..<hash], line[hash...end], line[line.index(after: end)...])
            }
            start = line.index(after: hash)
        }
        return nil
    }

    /// `pattern$opt1,opt2=x` → pattern and option names (`~` dropped). A `$` inside a regex
    /// pattern (`/…$/`) is not an option separator.
    private static func splitOptions(_ rule: Substring) -> (Substring, [Substring]) {
        let searchFrom = rule.hasPrefix("/") ? (rule.dropFirst().lastIndex(of: "/") ?? rule.startIndex) : rule.startIndex
        guard let dollar = rule[searchFrom...].lastIndex(of: "$") else { return (rule, []) }
        let options = rule[rule.index(after: dollar)...].split(separator: ",").map { option in
            option.prefix { $0 != "=" }.drop { $0 == "~" }
        }
        return (rule[..<dollar], options)
    }

    /// `||https://*^` → "" : what's left of a pattern without anchors, wildcards and schemes.
    private static func strippingAnchors(_ pattern: Substring) -> Substring {
        let filler: Set<Character> = ["|", "*", "^", "/"]
        var rest = pattern.drop { filler.contains($0) }
        var changed = true
        while changed {
            changed = false
            for scheme in ["https", "http", "wss", "ws", ":"] where rest.hasPrefix(scheme) {
                rest = rest.dropFirst(scheme.count).drop { filler.contains($0) || $0 == ":" }
                changed = true
            }
        }
        while let last = rest.last, filler.contains(last) { rest = rest.dropLast() }
        return rest
    }
}
