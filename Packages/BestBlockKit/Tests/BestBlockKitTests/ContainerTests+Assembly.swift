import Foundation
import Testing
@testable import BestBlockCore
@testable import BestBlockKit

/// Building each blocker's JSON from its sections and the per-site exceptions.
extension ContainerTests {
    @Test @MainActor func exceptionsFollowTheirSection() async throws {
        try write(.trackersExtra, "tracker.example")
        try write(.malware, "malware.example")
        var state = ProtectionState()
        state.setSiteRule(domain: "news.org", disabledCategories: [.privacy])

        let json = RuleAssembler.activeJSON(for: .security, state: state)
        let rules = try parse(json)
        // tracker rule, privacy exception for news.org, malware rule: malware stays blocked on news.org.
        #expect(rules.count == 3)
        #expect((rules[1]["trigger"] as? [String: Any])?["if-domain"] as? [String] == ["*news.org"])
        #expect((rules[2]["trigger"] as? [String: Any])?["url-filter"] as? String == "malware.example")
        try await compileInWebKit(json, id: "sections")
    }

    @Test func adsAndAnnoyancesShareOneSiteException() throws {
        try write(.ads, "ad.example")
        try write(.annoyances, "popup.example")
        var state = ProtectionState()
        state.setSiteRule(domain: "a.com", disabledCategories: [.ads])
        let rules = try parse(RuleAssembler.activeJSON(for: .ads, state: state))
        #expect(rules.count == 3)
        #expect((rules[2]["action"] as? [String: Any])?["type"] as? String == "ignore-previous-rules")
    }

    @Test func disabledCategoriesAreLeftOut() throws {
        try write(.trackersExtra, "tracker.example")
        try write(.malware, "malware.example")
        var state = ProtectionState()
        state.setCategory(.privacy, enabled: false)
        #expect(try parse(RuleAssembler.activeJSON(for: .security, state: state)).count == 1)
        state.setCategory(.security, enabled: false)
        #expect(RuleAssembler.activeJSON(for: .security, state: state) == Data(RuleAssembler.noOpRulesJSON.utf8))
    }

    @Test @MainActor func localExceptionsCompile() async throws {
        try write(.ads, "ad.example")
        var state = ProtectionState()
        state.setSiteRule(domain: "localhost", disabledCategories: [.ads])
        state.setSiteRule(domain: "127.0.0.1", disabledCategories: [.ads])
        try await compileInWebKit(RuleAssembler.activeJSON(for: .ads, state: state), id: "local")
    }

    @Test @MainActor func noOpCompiles() async throws {
        try await compileInWebKit(Data(RuleAssembler.noOpRulesJSON.utf8), id: "noop")
    }

    /// What `apply` streams to disk is exactly what `activeJSON` builds in memory.
    @Test func streamedOutputMatches() throws {
        try write(.ads, "ad.example")
        try write(.annoyances, "popup.example")
        var state = ProtectionState()
        state.setSiteRule(domain: "a.com", disabledCategories: [.ads])
        for state in [state, { var off = state; off.setCategory(.ads, enabled: false); off.setCategory(.annoyances, enabled: false); return off }()] {
            try RuleAssembler.writeActiveJSON(for: .ads, state: state)
            #expect(try Data(contentsOf: ContentBlocker.ads.activeRulesURL) == RuleAssembler.activeJSON(for: .ads, state: state))
        }
    }
}
