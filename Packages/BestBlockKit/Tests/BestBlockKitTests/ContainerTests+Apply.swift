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

    /// Safari sometimes drops a reload that follows another closely: asking again works. Other
    /// errors would only repeat, so they're reported at once.
    @Test func interruptedReloadIsTriedAgain() async {
        func attempts(_ results: [(any Error)?]) async -> (took: Bool, tries: Int) {
            var tries = 0
            let took = await ContentBlocker.retryingInterrupted(waits: [.zero, .zero]) {
                defer { tries += 1 }
                return results[min(tries, results.count - 1)]
            }
            return (took, tries)
        }
        let interrupted = NSError(domain: "SFErrorDomain", code: 3)
        #expect(await attempts([nil]) == (true, 1))
        #expect(await attempts([interrupted, nil]) == (true, 2))
        #expect(await attempts([interrupted]) == (false, 3))
        #expect(await attempts([NSError(domain: NSCocoaErrorDomain, code: NSXPCConnectionInterrupted), nil]) == (true, 2))
        #expect(await attempts([NSError(domain: "SFErrorDomain", code: 1), nil]) == (false, 1))
    }

    /// iOS kills an app that is suspended while it holds a lock in the shared container, and Safari
    /// can take longer than the time an app gets in the background.
    @Test func lockIsFreeWhileSafariLoads() async throws {
        try write(.ads, "ad.example")
        let lock = BestBlock.containerURL.appendingPathComponent("apply.lock")
        let reloaded = await RuleAssembler.apply { _ in
            let fd = open(lock.path, O_RDWR)
            defer { close(fd) }
            // The other blockers take it for a moment to record their result.
            for _ in 0..<200 {
                if flock(fd, LOCK_EX | LOCK_NB) == 0 { return true }
                try? await Task.sleep(for: .milliseconds(5))
            }
            return false
        }
        #expect(reloaded.count == 3)
    }

    /// The popup can write newer rules while the app's reload is running. Safari has to end up with
    /// those, and the app must not record its own older ones as applied.
    @Test func newerRulesFromAnotherProcessWin() async throws {
        try write(.ads, "ad.example")
        let adsLoads = Counter()
        await RuleAssembler.apply { blocker in
            if blocker == .ads, await adsLoads.next() == 1 {
                try? Data(RuleAssembler.noOpRulesJSON.utf8).write(to: blocker.activeRulesURL, options: .atomic)
            }
            return true
        }
        #expect(await adsLoads.count == 2)
        #expect(await RuleAssembler.apply { _ in true } == [.ads])
    }

    actor Counter {
        var count = 0
        func next() -> Int { count += 1; return count }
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
