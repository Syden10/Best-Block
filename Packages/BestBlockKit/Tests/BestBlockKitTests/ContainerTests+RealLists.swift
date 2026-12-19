import Foundation
import Testing
@testable import BestBlockCore
@testable import BestBlockKit

/// The bundled lists, converted for real.
extension ContainerTests {
    /// Converts the real bundled lists (~10 s): every blocker must fit Safari's limit with
    /// nothing dropped, and WebKit must accept it with per-site exceptions in place.
    @Test @MainActor func realListsFitAndCompile() async throws {
        // All regional lists included: the limit must hold for every language.
        let compiler = RuleCompiler(store: FilterListStore(bundledDirectory: repoFilterLists, languages: nil))
        var counts: [RuleSection: Int] = [:]
        for section in RuleSection.allCases {
            #expect(!compiler.store.sources(for: section).isEmpty, "\(section) has no lists")
            counts[section] = compiler.compileSection(section)
            #expect(counts[section]! > 100)
        }

        var state = ProtectionState()
        state.setSiteRule(domain: "example.com", disabledCategories: Set(FilterCategory.siteCategories))
        for blocker in ContentBlocker.allCases {
            let total = blocker.sections.reduce(0) { $0 + counts[$1]! }
            #expect(total <= RuleCompiler.rulesPerBlocker, "\(blocker) has \(total) rules")
            try await compileInWebKit(RuleAssembler.activeJSON(for: blocker, state: state), id: blocker.rawValue)
        }

        // For Scripts/score-test-sites.swift: BESTBLOCK_DUMP_DIR=<dir> swift test --filter realLists
        if let dir = ProcessInfo.processInfo.environment["BESTBLOCK_DUMP_DIR"] {
            for blocker in ContentBlocker.allCases {
                try RuleAssembler.activeJSON(for: blocker, state: ProtectionState())
                    .write(to: URL(fileURLWithPath: dir).appendingPathComponent("active-\(blocker.rawValue).json"))
            }
        }
    }
}
