import Foundation
import Testing
@testable import BestBlockCore
@testable import BestBlockKit

/// Tests that write to the shared container. Serialized: they share `containerOverride`.
/// The tests themselves are in `ContainerTests+*.swift`, by what they cover.
@Suite(.serialized) struct ContainerTests {
    init() {
        BestBlock.containerOverride = FileManager.default.temporaryDirectory
            .appendingPathComponent("bestblock-tests-\(UUID().uuidString)", isDirectory: true)
    }

    func write(_ section: RuleSection, _ urlFilter: String) throws {
        let json = #"[{"trigger":{"url-filter":"\#(urlFilter)"},"action":{"type":"block"}}]"#
        try Data(json.utf8).write(to: section.rulesURL)
    }

    actor Steps {
        var all: [RulesProgress] = []
        func add(_ step: RulesProgress) { all.append(step) }
    }

    func stubStore() throws -> FilterListStore {
        let bundled = FileManager.default.temporaryDirectory.appendingPathComponent("bestblock-bundle-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: bundled, withIntermediateDirectories: true)
        try "ads\tlist.txt\thttps://lists.invalid/list.txt\n".write(to: bundled.appendingPathComponent("sources.tsv"), atomically: true, encoding: .utf8)
        let good = (0..<2_000).map { "||ad\($0).example^" }.joined(separator: "\n")
        try ListFile.write(Data(good.utf8), to: bundled.appendingPathComponent("list.txt"))
        return FilterListStore(bundledDirectory: bundled, languages: nil)
    }
}
