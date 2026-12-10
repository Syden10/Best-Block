import BestBlockCore
import Foundation

/// Rule counts shown in the app after a compile.
public struct CompileStats: Codable, Sendable, Equatable {
    /// Safari rules per section.
    public var sectionRules: [String: Int] = [:]
    /// Rules dropped to stay under Safari's per-blocker limit, per section.
    public var discarded: [String: Int] = [:]
    public var compiledAt: Date = .distantPast

    public init() {}

    public func rules(in blocker: ContentBlocker) -> Int {
        blocker.sections.reduce(0) { $0 + (sectionRules[$1.rawValue] ?? 0) }
    }

    public var totalRules: Int { sectionRules.values.reduce(0, +) }

    static var url: URL { BestBlock.directory("rules").appendingPathComponent("stats.json") }

    public static func load() -> CompileStats {
        (try? JSONDecoder().decode(CompileStats.self, from: Data(contentsOf: url))) ?? CompileStats()
    }

    public func save() {
        if let data = try? JSONEncoder().encode(self) { try? data.write(to: Self.url, options: .atomic) }
    }
}
