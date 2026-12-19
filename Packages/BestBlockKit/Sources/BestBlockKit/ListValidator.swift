import Foundation

/// Checks a downloaded filter list before it replaces the copy in use. Lists come from third
/// parties, so a compromised or broken source must not be able to:
///
/// - **blank the web or switch off a blocker** with one broad rule: blocking, hiding or allowing
///   everything (`*`, `|https://`, `##body`, `@@*$document`) without limiting it to some sites,
///   or a whole common TLD or kind of element (`||com^`, `@@||net^$document`, `##div`);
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

        mutating func add(_ line: Substring) {
            rules += 1
            if line.starts(withASCII: "@@") { exceptions += 1 }
        }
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

        // Baselines are trusted copies: they only need counting.
        let old = baselines.compactMap { String(data: $0, encoding: .utf8) }.map(count)
        guard !old.isEmpty else { return nil }
        let problems = old.map { changeProblem(from: $0, to: new) }
        return problems.contains(nil) ? nil : problems.first!
    }

    /// Counts rules, stopping at the first rule that applies to every site.
    static func scan(_ text: String) -> Result<Counts, Problem> {
        var counts = Counts()
        for line in rules(in: text) {
            counts.add(line)
            if isBroad(line) { return .failure(.broadRule(String(line.prefix(200)))) }
        }
        return .success(counts)
    }

    static func count(_ text: String) -> Counts {
        rules(in: text).reduce(into: Counts()) { $0.add($1) }
    }

    /// Rule lines: comments, headers and blank lines left out.
    private static func rules(in text: String) -> some Sequence<Substring> {
        text.split(whereSeparator: \.isNewline).lazy.map(\.trimmingLine).filter { line in
            guard let first = line.utf8.first else { return false }
            return first != UInt8(ascii: "!") && first != UInt8(ascii: "[") && !line.starts(withASCII: "# ")
        }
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
        if line.hasByte(UInt8(ascii: "#")), let cosmetic = cosmeticParts(line) {
            // Element hiding (and CSS injection) on every site, aimed at the whole page.
            guard cosmetic.domains.isEmpty, ["##", "#?#", "#$#"].contains(cosmetic.marker) else { return false }
            let selector = cosmetic.body.prefix { $0 != "{" }
            // `div, .ad` hides every div: any part of a selector list is enough.
            return selectorList(selector).contains { part in
                let part = part.split(whereSeparator: \.isWhitespace).joined(separator: " ")
                return broadSelectors.contains(part) || pageTags.contains(part)
            }
        }

        let body = line.starts(withASCII: "@@") ? line.dropFirst(2) : line
        // Most rules name a host (`||ads.example.com^…`): never every site. Checked first, as the
        // general checks below are far slower and every line of every download goes through here.
        if body.starts(withASCII: "||"), body.dropFirst(2).leadingDomain.hasByte(.dot) { return false }
        let (pattern, options) = splitOptions(body)
        if options.contains(where: scopingOptions.contains) { return false }

        if pattern.utf8.count > 2, pattern.hasPrefix("/"), pattern.hasSuffix("/") {
            // A regular expression: broad if almost nothing is left once "any URL" parts go.
            var core = String(pattern.dropFirst().dropLast())
            for token in [#"\/"#, ".*", ".+", "https?", "http", "^", "$", ":", "|", "/", "?", "."] {
                core = core.replacingOccurrences(of: token, with: "")
            }
            return core.count < 3
        }
        if strippingAnchors(pattern).isEmpty { return true }
        // Malware lists block abused TLDs (`||loan^$document`); allowing one, or blocking one
        // that most of the web uses, is never legitimate.
        guard let tld = wholeTLD(pattern) else { return false }
        return line.hasPrefix("@@") || commonTLDs.contains(tld) || tld.count == 2
    }

    /// Standard elements that make up every page. Hiding one of them everywhere blanks the web.
    /// Lists do hide custom elements (`amp-ad`) and odd tags (`adblocker`) everywhere.
    private static let pageTags: Set<String> = [
        "a", "article", "aside", "button", "dd", "div", "dl", "dt", "figure", "footer", "form",
        "h1", "h2", "h3", "h4", "h5", "h6", "header", "iframe", "img", "input", "label", "li",
        "main", "nav", "ol", "p", "picture", "section", "span", "svg", "table", "tbody", "td",
        "th", "tr", "ul", "video",
    ]

    /// Top-level domains most of the web is on. Every two-letter (country) TLD counts too.
    private static let commonTLDs: Set<Substring> = [
        "com", "net", "org", "edu", "gov", "info", "biz", "io", "app", "dev", "blog", "online", "site",
    ]

    /// Splits `a, b:not(c, d)` at its top-level commas only.
    private static func selectorList(_ selector: Substring) -> [Substring] {
        var parts: [Substring] = []
        var depth = 0
        var start = selector.startIndex
        for index in selector.indices {
            switch selector[index] {
            case "(", "[": depth += 1
            case ")", "]": depth -= 1
            case "," where depth == 0:
                parts.append(selector[start..<index])
                start = selector.index(after: index)
            default: break
            }
        }
        parts.append(selector[start...])
        return parts
    }

    /// `||com^`, `||*.net/`: the TLD when a domain anchor names only a top-level domain, so the
    /// rule matches every site under it. `||transfermarkt.*` (any TLD) and `||twitter-badges.`
    /// (a name under any TLD) are not this.
    private static func wholeTLD(_ pattern: Substring) -> Substring? {
        guard pattern.hasPrefix("||") else { return nil }
        let body = pattern.dropFirst(2)
        var host = body.prefix { $0.isLetter || $0.isNumber || "-.*_".contains($0) }
        // `||com/landers/spin` is one path on every .com site: narrow enough.
        let rest = body.dropFirst(host.count)
        guard rest.allSatisfy({ "^|/*".contains($0) }) else { return nil }
        while host.hasPrefix("*.") { host = host.dropFirst(2) }
        guard !host.isEmpty, !host.contains("."), !host.contains("*") else { return nil }
        return host.lowercased()[...]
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
