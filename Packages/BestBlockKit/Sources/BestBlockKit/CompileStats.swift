import BestBlockCore
import Foundation

/// Rule counts shown in the app after a compile.
public struct CompileStats: Codable, Sendable, Equatable {
    /// Safari rules per section.
    public var sectionRules: [String: Int] = [:]
    /// Rules dropped to stay under Safari's per-blocker limit, per section.
    public var discarded: [String: Int] = [:]
    public var compiledAt: Date = .distantPast
    /// `FilterListStore.fingerprint` of each section's lists when it was compiled.
    public var inputs: [String: String] = [:]

    public init() {}

    /// Tolerant decoding: stats from older versions keep their counts.
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        sectionRules = try c.decodeIfPresent([String: Int].self, forKey: .sectionRules) ?? [:]
        discarded = try c.decodeIfPresent([String: Int].self, forKey: .discarded) ?? [:]
        compiledAt = try c.decodeIfPresent(Date.self, forKey: .compiledAt) ?? .distantPast
        inputs = try c.decodeIfPresent([String: String].self, forKey: .inputs) ?? [:]
    }

    public func rules(in blocker: ContentBlocker) -> Int {
        blocker.sections.reduce(0) { $0 + (sectionRules[$1.rawValue] ?? 0) }
    }

    public var totalRules: Int { sectionRules.values.reduce(0, +) }

    static var url: URL { BestBlock.directory("rules").appendingPathComponent("stats.json") }

    /// When the stats last changed, to skip re-reading a file nobody wrote.
    public static var modificationDate: Date? { BestBlock.modificationDate(of: url) }

    public static func load() -> CompileStats {
        (try? JSONDecoder().decode(CompileStats.self, from: Data(contentsOf: url))) ?? CompileStats()
    }

    public func save() {
        if let data = try? JSONEncoder().encode(self) { try? data.write(to: Self.url, options: .atomic) }
    }
}
