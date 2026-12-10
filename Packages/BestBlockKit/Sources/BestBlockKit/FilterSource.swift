import BestBlockCore
import Foundation

/// One filter list and the section it compiles into.
public struct FilterSource: Sendable, Hashable {
    public let section: RuleSection
    public let file: String
    /// nil for lists that only ship inside the app (our own extra rules).
    public let url: URL?
    /// Regional lists: only used when one of these is a preferred language. Empty = always.
    public let languages: Set<String>

    /// Parses `sources.tsv` (columns: section, file, url|bundled, optional languages).
    public static func parse(_ text: String) -> [FilterSource] {
        text.split(whereSeparator: \.isNewline).compactMap { line in
            guard !line.hasPrefix("#") else { return nil }
            let cols = line.split(separator: "\t").map(String.init)
            guard cols.count == 3 || cols.count == 4, let section = RuleSection(rawValue: cols[0]) else { return nil }
            // Lists are only ever fetched over HTTPS.
            let url = cols[2] == "bundled" ? nil : URL(string: cols[2]).flatMap { $0.scheme == "https" ? $0 : nil }
            guard cols[2] == "bundled" || url != nil else { return nil }
            return FilterSource(section: section, file: cols[1], url: url,
                                languages: cols.count == 4 ? Set(cols[3].split(separator: ",").map(String.init)) : [])
        }
    }
}
