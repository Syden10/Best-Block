import Foundation

/// How far a compile or apply has got, so the app can say when Safari has the new rules.
/// Converting is the app's own work; loading is Safari compiling each blocker, which takes
/// seconds per blocker and is when the rules actually start to block.
public enum RulesProgress: Sendable, Equatable {
    case converting(done: Int, of: Int)
    case loading(done: Int, of: Int)
}

/// Awaited by the reporter, so updates arrive in order.
public typealias RulesProgressHandler = @Sendable (RulesProgress) async -> Void
