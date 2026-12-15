import Foundation

/// Runs async operations one at a time, in the order they arrive. An actor alone doesn't do
/// this: it lets a second call start while the first is suspended at an `await`.
public actor SerialGate {
    private var tail: Task<Void, Never>?

    public init() {}

    public func run<T: Sendable>(_ operation: @escaping @Sendable () async -> T) async -> T {
        let previous = tail
        let task = Task {
            await previous?.value
            return await operation()
        }
        tail = Task { _ = await task.value }
        return await task.value
    }
}
