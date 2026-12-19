import Foundation
import Testing
@testable import BestBlockCore
@testable import BestBlockKit

@Suite struct OptimizerTests {
    func optimize(_ text: String, alreadyBlocked: Set<Substring> = []) -> [String] {
        RuleOptimizer.optimize(text.split(separator: "\n"), alreadyBlocked: alreadyBlocked).map(String.init)
    }

    @Test func dropsRulesCoveredByADomainBlock() {
        let rules = optimize("""
        ! comment
        ||tracker.com^
        ||tracker.com^
        ||cdn.tracker.com^
        ||tracker.com^$third-party
        ||tracker.com/pixel.gif
        ||api.tracker.com/collect$xhr,3p
        """)
        #expect(rules == ["||tracker.com^"])
    }

    @Test func keepsRulesThatChangeBehavior() {
        let rules = optimize("""
        ||tracker.com^
        ||tracker.com^$important
        ||tracker.com/x$redirect=noopjs
        ||tracker.com^$document
        ||tracker.com^$domain=example.com
        @@||tracker.com/allowed.js
        tracker.com##.banner
        ||tracker.com.evil.net^
        ||other.com/tracker.com^
        """)
        #expect(rules.count == 9)
    }

    @Test func normalizesAllOption() {
        #expect(optimize("||bad.com^$all\n||bad.com^") == ["||bad.com^"])
        #expect(optimize("||bad.com/x.exe^$all") == ["||bad.com/x.exe"])
        #expect(optimize("||bad.com/*.exe^$all") == ["||bad.com/*.exe^$all"])
    }

    @Test func skipsWhatAnotherSectionBlocks() {
        let rules = optimize("||a.com^\n||sub.b.com^\n||c.com/x", alreadyBlocked: ["a.com", "b.com"])
        #expect(rules == ["||c.com/x"])
    }

    @Test func neverTreatsATLDAsCovering() {
        #expect(optimize("||com^\n||example.com^") == ["||com^", "||example.com^"])
    }

    /// Spaces and tabs around a rule (and non-ASCII spaces) don't make it a different rule.
    @Test func trimsWhitespaceAroundRules() {
        #expect(optimize("  ||a.com^\t\n||a.com^\n\u{A0}||b.com^ \n \t ") == ["||a.com^", "||b.com^"])
    }
}
