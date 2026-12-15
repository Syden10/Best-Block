#if os(macOS)
import AppKit

/// Adds View › Enter Full Screen (⌃⌘F). AppKit normally puts it in the View menu itself, but this
/// app's View menu comes from SwiftUI and stays empty, so the shortcut did nothing. A SwiftUI
/// button can't follow the window's state either (its title stayed "Enter" in full screen), so
/// this is the AppKit item: wired to `toggleFullScreen:`, the window retitles it Enter or Exit.
/// As the app delegate it also starts `FullScreenToolbar`.
@MainActor
final class FullScreenMenu: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        Self.addItem()
        FullScreenToolbar.start()
        // SwiftUI can rebuild the main menu; put the item back if it does.
        NotificationCenter.default.addObserver(forName: NSMenu.didBeginTrackingNotification, object: nil, queue: .main) { _ in
            MainActor.assumeIsolated { FullScreenMenu.addItem() }
        }
    }

    static func addItem() {
        guard let view = NSApp.mainMenu?.items.first(where: { $0.title == "View" })?.submenu,
              !view.items.contains(where: { $0.action == #selector(NSWindow.toggleFullScreen(_:)) }) else { return }
        let item = NSMenuItem(title: "Enter Full Screen", action: #selector(NSWindow.toggleFullScreen(_:)), keyEquivalent: "f")
        item.keyEquivalentModifierMask = [.command, .control]
        view.addItem(item)
    }
}
#endif
