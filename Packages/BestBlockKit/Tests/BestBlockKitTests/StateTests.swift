import Foundation
import Testing
@testable import BestBlockCore
@testable import BestBlockKit

@Suite struct StateTests {
    @Test func localHostsAndIPsMatchExactly() {
        var state = ProtectionState()
        state.setSiteRule(domain: "localhost", disabledCategories: [.ads])
        state.setSiteRule(domain: "10.0.0.5", disabledCategories: [.ads])
        #expect(!state.isActive(.ads, onHost: "localhost"))
        #expect(!state.isActive(.ads, onHost: "app.localhost"))
        #expect(!state.isActive(.ads, onHost: "10.0.0.5"))
        #expect(state.isActive(.ads, onHost: "20.10.0.5"))
    }

    @Test func siteRuleCoversSubdomains() {
        var state = ProtectionState()
        state.setSiteRule(domain: "example.com", disabledCategories: [.ads])
        #expect(!state.isActive(.ads, onHost: "www.news.example.com"))
        #expect(!state.isActive(.annoyances, onHost: "example.com"), "annoyances follow the site's ads switch")
        #expect(state.isActive(.privacy, onHost: "www.news.example.com"))
        #expect(state.isActive(.ads, onHost: "example.org"))
        state.setSiteRule(domain: "example.com", disabledCategories: [])
        #expect(state.siteRules.isEmpty)
    }

    @Test func masterSwitchDisablesEverything() {
        var state = ProtectionState()
        state.isEnabled = false
        #expect(FilterCategory.allCases.allSatisfy { !state.isActive($0, onHost: nil) })
    }

    @Test func oldSettingsSurviveDecoding() throws {
        let old = #"{"isEnabled":true,"disabledCategories":["advanced","annoyances"],"autoUpdateFilters":false,"#
            + #""siteRules":[{"domain":"a.com","disabledCategories":["ads","advanced","annoyances"]}]}"#
        let state = try JSONDecoder().decode(ProtectionState.self, from: Data(old.utf8))
        #expect(state.disabledCategories == [.annoyances])
        #expect(state.autoUpdateFilters == false)
        #expect(state.siteRules.first?.disabledCategories == [.ads])
    }

    @Test func statsFromOlderVersionsKeepTheirCounts() throws {
        let stats = try JSONDecoder().decode(CompileStats.self, from: Data(#"{"sectionRules":{"ads":5}}"#.utf8))
        #expect(stats.sectionRules == ["ads": 5])
        #expect(stats.inputs.isEmpty)
    }
}
