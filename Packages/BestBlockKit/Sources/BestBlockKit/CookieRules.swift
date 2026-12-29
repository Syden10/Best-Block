import Foundation

/// Adapts cookie-notice lists to what Safari can do.
///
/// Many sites stop the page from scrolling while their cookie notice is open. The lists hide the
/// notice, then undo the lock with a style (`site.com#$#body { overflow: auto }`) or answer the
/// notice with a script (`site.com#%#//scriptlet('trusted-click-element', …)`). Safari's content
/// blockers can do neither, so the notice would be gone and the page frozen. Instead:
///
/// - Consent services (Didomi, Sourcepoint, …) that a list blocks everywhere but allows on a site,
///   counting on such a rule there, stay blocked on that site: no notice and no lock.
/// - Other sites known to lock keep their notice. Answered once, it stays away: the site's own
///   requests are allowed too, since the lists also block ones that save the answer.
enum CookieRules {
    static func adapt(_ lines: [Substring]) -> [Substring] {
        let lines = lines.map(\.trimmingLine)
        var services = Set<Substring>()
        var locked = Set<Substring>()
        var helped = Set<Substring>()
        var shownEverywhere = Set<Substring>()
        for line in lines where line.utf8.first != UInt8(ascii: "!") {
            if let service = blockedService(line) {
                services.insert(service)
            } else if line.starts(withASCII: "#@#") {
                shownEverywhere.insert(line.dropFirst(3))
            } else if let (domains, body) = siteRule(line, separators: ["#$#", "#$?#"]) {
                if unlocksScrolling(body) { locked.formUnion(domains) }
            } else if let (domains, _) = siteRule(line, separators: ["#%#"]) {
                helped.formUnion(domains)
            }
        }
        helped.formUnion(locked)

        var blockedAgain = Set<Substring>()
        var result: [Substring] = []
        result.reserveCapacity(lines.count + 1)
        for line in lines {
            if line.starts(withASCII: "#@#") { continue }
            if line.starts(withASCII: "##"), shownEverywhere.contains(line.dropFirst(2)) { continue }
            guard let exception = ServiceException(line), isCovered(exception.service, by: services) else {
                result.append(line)
                continue
            }
            let dropped = exception.domains.filter { isCovered($0, by: helped) }
            blockedAgain.formUnion(dropped)
            if dropped.isEmpty {
                result.append(line)
            } else if let rest = exception.removing(Set(dropped)) {
                result.append(rest)
            }
        }

        let shown = locked.filter { !isCovered($0, by: blockedAgain) }.sorted()
        if !shown.isEmpty {
            let sites = shown.joined(separator: "|")
            result.append("\(everythingAllowed)elemhide,domain=\(sites)")
            result.append("\(everythingAllowed)xmlhttprequest,~third-party,domain=\(sites)")
        }
        return result
    }

    /// Start of the exceptions `adapt` adds. They match everything, so they must stay in the
    /// cookie section: later in the blocker they would switch off ad rules too.
    private static let everythingAllowed = "@@*$"

    /// The lists' own exceptions, for sections that come later in the same blocker: Safari only
    /// lets an exception cancel rules before it.
    static func exceptions(in adapted: [Substring]) -> [Substring] {
        adapted.filter { line in
            line.starts(withASCII: "@@") ? !line.hasPrefix(everythingAllowed) : line.contains("#@#")
        }
    }

    /// `||service.com^` or `||service.com^$third-party`: blocked wherever other sites load it.
    private static func blockedService(_ line: Substring) -> Substring? {
        guard line.starts(withASCII: "||") else { return nil }
        let domain = line.dropFirst(2).leadingDomain
        let rest = line[domain.endIndex...]
        return domain.hasByte(.dot) && (rest == "^" || rest == "^$third-party") ? domain : nil
    }

    /// A rule limited to some sites, `a.com,b.com<separator>body`. Exclusions (`~a.com`) are left out.
    private static func siteRule(_ line: Substring, separators: [String]) -> ([Substring], Substring)? {
        for separator in separators {
            guard let range = line.range(of: separator) else { continue }
            var sites = line[..<range.lowerBound]
            // Modifiers such as `[$path=/page]` come before the sites.
            if sites.first == "[" { sites = sites.lastIndex(of: "]").map { sites[sites.index(after: $0)...] } ?? "" }
            let domains = sites.split(separator: ",").filter(isSite)
            return domains.isEmpty ? nil : (domains, line[range.upperBound...])
        }
        return nil
    }

    /// `example.com`, or `example.*` for any ending.
    private static func isSite(_ name: Substring) -> Bool {
        let base = name.hasSuffix(".*") ? name.dropLast(2) : name
        return !base.isEmpty && base.isDomainName && (name.hasSuffix(".*") || name.hasByte(.dot))
    }

    private static func unlocksScrolling(_ style: Substring) -> Bool {
        style.contains("overflow") || (style.contains("position:") && (style.hasPrefix("body") || style.hasPrefix("html")))
    }

    /// Whether `domain` or one of its parents is in `set`.
    private static func isCovered(_ domain: Substring, by set: Set<Substring>) -> Bool {
        var candidate = domain
        while !candidate.isEmpty {
            if set.contains(candidate) { return true }
            candidate = candidate.afterFirstDot
        }
        return false
    }

    /// `@@||service.com/path$domain=a.com|b.com`: allows a service on some sites.
    private struct ServiceException {
        let service: Substring
        let domains: [Substring]
        private let pattern: Substring
        private let options: [Substring]

        init?(_ line: Substring) {
            guard line.starts(withASCII: "@@||"), let dollar = line.lastIndex(of: "$") else { return nil }
            pattern = line[..<dollar]
            options = line[line.index(after: dollar)...].split(separator: ",")
            service = line.dropFirst(4).leadingDomain
            guard let list = options.first(where: { $0.starts(withASCII: "domain=") }) else { return nil }
            domains = list.dropFirst(7).split(separator: "|")
            // `domain=~a.com` means everywhere else: there is no list of sites to shorten.
            guard !domains.contains(where: { $0.hasPrefix("~") }) else { return nil }
        }

        /// The same rule without `sites`, or nil when none are left.
        func removing(_ sites: Set<Substring>) -> Substring? {
            let left = domains.filter { !sites.contains($0) }
            guard !left.isEmpty else { return nil }
            let kept = options.map { $0.starts(withASCII: "domain=") ? "domain=" + left.joined(separator: "|") : String($0) }
            return "\(pattern)$\(kept.joined(separator: ","))"
        }
    }
}
