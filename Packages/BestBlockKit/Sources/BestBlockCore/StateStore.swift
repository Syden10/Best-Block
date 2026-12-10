import Foundation

/// Reads and writes `ProtectionState` in the App Group container.
/// Safe to use from any process: changes go through `update`, which holds a file lock shared by
/// the app and every extension, so two processes changing settings at once can't lose a change.
/// Writes are atomic and announced with a Darwin notification.
public enum StateStore {
    static var fileURL: URL { BestBlock.containerURL.appendingPathComponent("state.json") }
    private static var lockURL: URL { BestBlock.containerURL.appendingPathComponent("state.lock") }

    public static func load() -> ProtectionState {
        guard let data = try? Data(contentsOf: fileURL),
              let state = try? JSONDecoder().decode(ProtectionState.self, from: data)
        else { return ProtectionState() }
        return state
    }

    /// Replaces the saved state. Prefer `update`, which can't overwrite another process's change.
    public static func save(_ state: ProtectionState) {
        withLock { write(state) }
    }

    /// Load, change, save in one step, under the cross-process lock.
    @discardableResult
    public static func update(_ change: (inout ProtectionState) -> Void) -> ProtectionState {
        withLock {
            var state = load()
            change(&state)
            write(state)
            return state
        }
    }

    private static func write(_ state: ProtectionState) {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        guard let data = try? encoder.encode(state) else { return }
        try? data.write(to: fileURL, options: .atomic)
        DarwinNotification.post(BestBlock.stateChangedNotification)
    }

    /// Runs `body` while holding an exclusive `flock` on a file in the shared container.
    /// Not reentrant: never call `save` or `update` from inside `body`.
    private static func withLock<T>(_ body: () -> T) -> T {
        let fd = open(lockURL.path, O_CREAT | O_RDWR | O_CLOEXEC, 0o600)
        guard fd >= 0 else { return body() } // no container (tests): nothing to coordinate with
        defer { close(fd) }
        flock(fd, LOCK_EX)
        defer { flock(fd, LOCK_UN) }
        return body()
    }
}

/// Minimal cross-process notifications (app ↔ extensions).
public enum DarwinNotification {
    public static func post(_ name: String) {
        CFNotificationCenterPostNotification(
            CFNotificationCenterGetDarwinNotifyCenter(), CFNotificationName(name as CFString), nil, nil, true)
    }

    /// Calls `handler` on the main queue whenever `name` is posted. Keep the returned token alive.
    public final class Observer: @unchecked Sendable {
        private let name: String
        private let handler: @Sendable () -> Void

        public init(_ name: String, handler: @escaping @Sendable () -> Void) {
            self.name = name
            self.handler = handler
            let center = CFNotificationCenterGetDarwinNotifyCenter()
            CFNotificationCenterAddObserver(center, Unmanaged.passUnretained(self).toOpaque(), { _, observer, _, _, _ in
                guard let observer else { return }
                let me = Unmanaged<Observer>.fromOpaque(observer).takeUnretainedValue()
                DispatchQueue.main.async { me.handler() }
            }, name as CFString, nil, .deliverImmediately)
        }

        deinit {
            CFNotificationCenterRemoveObserver(
                CFNotificationCenterGetDarwinNotifyCenter(), Unmanaged.passUnretained(self).toOpaque(),
                CFNotificationName(name as CFString), nil)
        }
    }
}
