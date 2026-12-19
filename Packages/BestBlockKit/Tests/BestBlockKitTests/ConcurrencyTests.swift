import Foundation
import Testing
@testable import BestBlockCore
@testable import BestBlockKit

@Suite struct ConcurrencyTests {
    /// Work submitted to a gate runs one at a time, in order, even when it suspends.
    @Test func gateRunsInOrderWithoutOverlap() async {
        let gate = SerialGate()
        let log = Log()
        await withTaskGroup(of: Void.self) { group in
            for index in 0..<5 {
                group.addTask {
                    await gate.run {
                        await log.append("start \(index)")
                        try? await Task.sleep(for: .milliseconds(5))
                        await log.append("end \(index)")
                    }
                }
                try? await Task.sleep(for: .milliseconds(1)) // submit in order
            }
        }
        let entries = await log.entries
        #expect(entries == (0..<5).flatMap { ["start \($0)", "end \($0)"] })
    }

    actor Log {
        var entries: [String] = []
        func append(_ entry: String) { entries.append(entry) }
    }
}
