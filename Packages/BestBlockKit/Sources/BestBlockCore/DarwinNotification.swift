import Foundation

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
