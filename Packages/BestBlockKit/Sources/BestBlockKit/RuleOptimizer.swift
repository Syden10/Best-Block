import Foundation

/// Shrinks filter lists before conversion by dropping rules that cannot change what gets
/// blocked. Fewer rules make a smaller blocker that Safari compiles and matches faster.
///
/// Removed:
/// - comments, blank lines and exact duplicates
/// - network rules on a domain that is already blocked unconditionally (`||domain^`), on the
///   same domain or a parent domain, when the rule's options only narrow what it matches
///
/// Rules with options that change behavior (`important`, `redirect`, `document`, `popup`,
/// `domain=`, `badfilter`, …) are always kept, as are exceptions and cosmetic rules.
enum RuleOptimizer {
    /// Options that only narrow which requests a rule matches.
    private static let narrowingOptions: Set<Substring> = [
        "third-party", "3p", "~third-party", "first-party", "1p", "script", "image", "stylesheet",
        "css", "xmlhttprequest", "xhr", "subdocument", "frame", "media", "font", "ping",
        "websocket", "other", "object", "match-case",
    ]

    /// - Parameters:
    ///   - lines: raw filter-list lines.
    ///   - alreadyBlocked: domains that another section of the same category blocks
    ///     unconditionally (see `blockedDomains`). Rules they cover are dropped here.
    static func optimize(_ lines: [Substring], alreadyBlocked: Set<Substring> = []) -> [Substring] {
        var seen = Set<Substring>(minimumCapacity: lines.count)
        var unique: [Substring] = []
        unique.reserveCapacity(lines.count)
        var blocked = alreadyBlocked

        for raw in lines {
            let line = normalize(raw)
            guard !line.isEmpty, line.first != "!", line.first != "[", seen.insert(line).inserted else { continue }
            unique.append(line)
            if let domain = unconditionalDomain(line) { blocked.insert(domain) }
        }

        return unique.filter { line in
            if let domain = unconditionalDomain(line) {
                // Keep unless another section blocks it, or a parent domain is blocked.
                return !isCovered(domain, by: alreadyBlocked) && !isCovered(parent(of: domain), by: blocked)
            }
            guard let (domain, options) = domainRule(line), options.map(isOnlyNarrowing) ?? true else { return true }
            return !isCovered(domain, by: blocked)
        }
    }

    /// Domains these lines block unconditionally.
    static func blockedDomains(_ lines: [Substring]) -> Set<Substring> {
        Set(lines.lazy.map(normalize).compactMap(unconditionalDomain))
    }

    /// Rewrites a rule into the form that converts to the fewest Safari rules.
    /// - `||domain^$all` → `||domain^` (the converter emits the same Safari rule for both)
    /// - `||domain/path^$all` → `||domain/path`: a trailing `^` makes the converter emit two
    ///   rules ("followed by a separator" and "end of URL"), a plain prefix only one. `$all`
    ///   rules come from malware lists, where also matching longer URLs on a bad path is fine.
    private static func normalize(_ raw: Substring) -> Substring {
        let line = raw.trimmingCharacters(in: .whitespaces)[...]
        guard line.hasPrefix("||"), line.hasSuffix("^$all") else { return line }
        let rule = line.dropLast(4)
        let body = rule.dropFirst(2).dropLast()
        if body.allSatisfy(isDomainCharacter) { return rule }
        if !body.contains(where: { "*|$^".contains($0) }) { return rule.dropLast() }
        return line
    }

    /// `||example.com^`: no path, no options. Blocks every request to the domain.
    private static func unconditionalDomain(_ line: Substring) -> Substring? {
        guard line.hasPrefix("||"), line.hasSuffix("^") else { return nil }
        let domain = line.dropFirst(2).dropLast()
        return domain.contains(".") && domain.allSatisfy(isDomainCharacter) ? domain : nil
    }

    /// A blocking rule anchored to a domain, `||domain…[$options]`: its domain and options.
    private static func domainRule(_ line: Substring) -> (Substring, Substring?)? {
        guard line.hasPrefix("||") else { return nil }
        let body = line.dropFirst(2)
        let domain = body.prefix(while: isDomainCharacter)
        // The domain must end at a separator: `||ads.example.com` alone would also match
        // `ads.example.com.evil.net`.
        guard domain.contains("."), let next = body.dropFirst(domain.count).first, "^/:?".contains(next)
        else { return nil }
        let options = body.lastIndex(of: "$").map { body[body.index(after: $0)...] }
        return (domain, options)
    }

    private static func isOnlyNarrowing(_ options: Substring) -> Bool {
        options.split(separator: ",").allSatisfy { narrowingOptions.contains($0) }
    }

    /// Whether `domain` or one of its parents (never a bare TLD) is in `blocked`.
    private static func isCovered(_ domain: Substring, by blocked: Set<Substring>) -> Bool {
        var candidate = domain
        while candidate.contains(".") {
            if blocked.contains(candidate) { return true }
            candidate = parent(of: candidate)
        }
        return false
    }

    private static func parent(of domain: Substring) -> Substring {
        guard let dot = domain.firstIndex(of: ".") else { return "" }
        return domain[domain.index(after: dot)...]
    }

    private static func isDomainCharacter(_ c: Character) -> Bool {
        c.isASCII && (c.isLetter || c.isNumber || c == "." || c == "-" || c == "_")
    }
}
