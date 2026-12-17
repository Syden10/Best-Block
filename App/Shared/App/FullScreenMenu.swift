#if os(macOS)
import AppKit

/// Full screen from the keyboard. This app's View menu comes from SwiftUI and stays empty, so
/// AppKit never added Enter Full Screen and no shortcut worked. This adds AppKit's item (wired to
/// `toggleFullScreen:`, so the window retitles it Enter or Exit); a few seconds after launch AppKit
/// adopts it and shows the system shortcut, 🌐F. ⌃⌘F, the older shortcut many apps still take, is
/// caught before the menu so it works whatever the menu shows. As the app delegate it also starts
/// `FullScreenToolbar`, and keeps the app running when its window closes.
@MainActor
final class FullScreenMenu: NSObject, NSApplicationDelegate {
    private var keyMonitor: Any?

    /// With a single `Window` scene SwiftUI quits when it closes, which would cut short a Safari
    /// reload still running after a change. Stay open like before; the URL or Dock brings it back.
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }

    func applicationDidFinishLaunching(_ notification: Notification) {
        Self.addItem()
        FullScreenToolbar.start()
        // SwiftUI can rebuild the main menu; put the item back if it does.
        NotificationCenter.default.addObserver(forName: NSMenu.didBeginTrackingNotification, object: nil, queue: .main) { _ in
            MainActor.assumeIsolated { FullScreenMenu.addItem() }
        }
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            guard event.modifierFlags.intersection(.deviceIndependentFlagsMask) == [.command, .control],
                  event.charactersIgnoringModifiers?.lowercased() == "f",
                  let window = NSApp.keyWindow ?? NSApp.mainWindow, window.styleMask.contains(.resizable) else { return event }
            window.toggleFullScreen(nil)
            return nil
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
