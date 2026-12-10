import Foundation

public enum Domain {
    /// Turns user input like "https://www.Example.com/path" into "example.com".
    /// Also accepts local development hosts: `localhost`, `*.localhost`, and IPv4 addresses
    /// (ports are dropped: "localhost:3000" → "localhost").
    ///
    /// Returns nil for anything else. The result only contains `a-z 0-9 . -`, so it is safe
    /// to put into Safari rule JSON as is.
    public static func normalize(_ input: String) -> String? {
        var text = input.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !text.isEmpty else { return nil }
        if !text.contains("://") { text = "https://" + text }
        guard var host = URLComponents(string: text)?.host else { return nil }
        while host.hasSuffix(".") { host.removeLast() }
        if host.hasPrefix("www.") { host.removeFirst(4) }

        let allowed = CharacterSet(charactersIn: "abcdefghijklmnopqrstuvwxyz0123456789.-")
        guard host.contains(".") || host == "localhost", host.count <= 253,
              host.unicodeScalars.allSatisfy(allowed.contains),
              !host.hasPrefix("."), !host.hasPrefix("-"), !host.contains("..")
        else {
            // Internationalised domains: let URL punycode-encode them, then validate again.
            if let idn = URL(string: "https://\(host)")?.host, idn != host { return normalize(idn) }
            return nil
        }
        // All-numeric hosts must be real IPv4 addresses (rejects "1.2" or "999.1.1.1").
        if host.allSatisfy({ $0.isASCII && ($0.isNumber || $0 == ".") }), !isIPv4(host) { return nil }
        return host
    }

    public static func isIPv4(_ host: String) -> Bool {
        let parts = host.split(separator: ".", omittingEmptySubsequences: false)
        // ASCII digits only: `Character.isNumber` also accepts "٣" or "½", which `Int` can't parse.
        return parts.count == 4 && parts.allSatisfy { part in
            (1...3).contains(part.count) && part.allSatisfy { $0.isASCII && $0.isNumber }
                && (Int(part).map { $0 <= 255 } ?? false)
        }
    }

    /// Whether `host` is already in the form `normalize` returns, so it is safe to put into
    /// Safari rule JSON as is.
    public static func isNormalized(_ host: String) -> Bool { normalize(host) == host }

    /// `host` followed by its parent domains, most specific first: `a.b.com` → `a.b.com`, `b.com`.
    /// IP addresses have no parents; `app.localhost` has `localhost`, like Safari's `*localhost`.
    public static func lookupChain(_ host: String) -> [String] {
        guard !isIPv4(host) else { return [host] }
        var chain = [host]
        var current = Substring(host)
        while let dot = current.firstIndex(of: ".") {
            current = current[current.index(after: dot)...]
            guard current.contains(".") || current == "localhost" else { break } // never a bare TLD
            chain.append(String(current))
        }
        return chain
    }
}
