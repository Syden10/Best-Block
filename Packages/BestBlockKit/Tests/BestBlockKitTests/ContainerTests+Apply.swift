import Foundation
import Testing
@testable import BestBlockCore
@testable import BestBlockKit

/// Getting rules into Safari, and what the app is told along the way.
extension ContainerTests {
    /// A reload Safari refused, or never got because iOS suspended the app, is retried next time;
    /// blockers Safari took aren't reloaded again.
    @Test func refusedReloadIsRetried() async throws {
        try write(.ads, "ad.example")
        let refused = await RuleAssembler.apply { $0 != .privacy }
        #expect(Set(refused) == [.ads, .security])

        let retried = await RuleAssembler.apply { _ in true }
        #expect(retried == [.privacy])
        #expect(await RuleAssembler.apply { _ in true }.isEmpty)
    }

    /// The app says when Safari has the rules: one step per blocker Safari took, so a refused one
    /// leaves the count short of the total, and nothing when there's nothing to reload.
    @Test func applyReportsLoadingProgress() async throws {
        try write(.ads, "ad.example")
        let steps = Steps()
        await RuleAssembler.apply(progress: { await steps.add($0) }) { $0 != .privacy }
        #expect(await steps.all == (0...2).map { .loading(done: $0, of: 3) })

        let again = Steps()
        await RuleAssembler.apply(progress: { await again.add($0) }) { _ in true }
        #expect(await again.all == [.loading(done: 0, of: 1), .loading(done: 1, of: 1)])


        let none = Steps()
        await RuleAssembler.apply(progress: { await none.add($0) }) { _ in true }
        #expect(await none.all.isEmpty)
        let refused = Steps()
        try write(.malware, "malware.example")
        await RuleAssembler.apply(progress: { await refused.add($0) }) { _ in false }
        #expect(await refused.all == [.loading(done: 0, of: 1)])
    }

    /// A big list takes Safari seconds to compile after it answers the reload; a tiny one, such as
    /// protection off, is ready at once and gets no countdown.
    @Test func compileTimeFollowsSize() {
        #expect(RulesProgress.compileSeconds(bytes: 17_000_000) == 5)
        #expect(RulesProgress.compileSeconds(bytes: 1_000) < RulesProgress.minimumCountdown)
    }

    @Test func bigListsReportCompiling() async throws {
        let rule = #"{"trigger":{"url-filter":"ad\#(String(repeating: "x", count: 200))"},"action":{"type":"block"}}"#
        try Data(("[" + Array(repeating: rule, count: 20_000).joined(separator: ",") + "]").utf8).write(to: RuleSection.ads.rulesURL)
        let steps = Steps()
        await RuleAssembler.apply(progress: { await steps.add($0) }) { _ in true }
        guard case let .compiling(seconds) = await steps.all.last else { Issue.record("no countdown"); return }
        #expect(seconds > 1)
    }
}
