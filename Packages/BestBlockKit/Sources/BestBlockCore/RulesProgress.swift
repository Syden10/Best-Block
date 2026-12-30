import Foundation

/// How far a compile or apply has got, so the app can say when Safari has the new rules.
/// Converting is the app's own work; loading is Safari compiling each blocker, which takes
/// seconds per blocker and is when the rules actually start to block.
public enum RulesProgress: Sendable, Equatable {
    /// Asking the list servers for newer lists. `checked` always follows, whatever they answered.
    case checking
    case checked
    case converting(done: Int, of: Int)
    case loading(done: Int, of: Int)
    /// Safari answers a reload once it has the JSON, then compiles it: a 16 MB list answers in
    /// under a second but takes about 6 s to compile, and pages loaded meanwhile still get ads.
    /// Nothing reports the end of that compile, so this is an estimate from the size.
    case compiling(seconds: Double)
}

extension RulesProgress {
    /// Safari's compile time for a blocker with `bytes` of rule JSON. Safari compiles blockers at
    /// the same time, so the largest one decides. Tuned by watching a test page on an M-series Mac:
    /// with the 16.8 MB Ads list, a 5 s countdown ended as Safari started blocking.
    public static func compileSeconds(bytes: Int) -> Double {
        Double(bytes) / 3_400_000
    }

    /// Below this Safari is done about as soon as it answers (turning protection off leaves a
    /// one-rule list), so there's nothing worth counting down.
    public static let minimumCountdown: Double = 1
}

/// Awaited by the reporter, so updates arrive in order.
public typealias RulesProgressHandler = @Sendable (RulesProgress) async -> Void
