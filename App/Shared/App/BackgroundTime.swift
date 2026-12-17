#if os(iOS)
import UIKit
#endif

/// Keeps work running after the user leaves the app. iOS suspends an app a few seconds after it
/// goes to the background: a settings change that was still reloading Safari's blockers would stop
/// halfway, and Safari would keep the old rules until the app was opened again.
@MainActor
enum BackgroundTime {
    static func run(_ name: String, _ body: () async -> Void) async {
        #if os(iOS)
        let token = Token()
        token.id = UIApplication.shared.beginBackgroundTask(withName: name) {
            // Out of time (about 30 s): iOS suspends the app. The next run picks up what's left.
            token.end()
        }
        defer { token.end() }
        #endif
        await body()
    }

    #if os(iOS)
    @MainActor private final class Token {
        var id = UIBackgroundTaskIdentifier.invalid

        func end() {
            guard id != .invalid else { return }
            UIApplication.shared.endBackgroundTask(id)
            id = .invalid
        }
    }
    #endif
}
