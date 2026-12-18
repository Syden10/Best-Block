#if os(macOS)
import AppKit
import SwiftUI

/// In full screen, AppKit moves the toolbar into its own window, fills it with a system grey and
/// dims it further with the scroll-edge effect (`NSScrollPocket`), so a band ran across the top:
/// darker than the case in dark, white in light. Neither SwiftUI's toolbar background nor
/// `scrollEdgeEffectHidden` reaches that window, so its background view is painted with `bar`,
/// the top colour of the case, and the pocket is hidden. If a later macOS renames these views,
/// this finds nothing and the system look stays: nothing breaks.
@MainActor
enum FullScreenToolbar {
    private static var observers: [NSObjectProtocol] = []
    private static var appearanceObservation: NSKeyValueObservation?
    private static var transitionWatch: CFRunLoopObserver?

    static func start() {
        let center = NotificationCenter.default
        // AppKit creates the toolbar window partway through the transition and snapshots it for the
        // animation, so painting once it ended showed the grey bar for a moment. While a transition
        // runs, every turn of the run loop paints it as soon as it exists, before it's first drawn.
        for name in [NSWindow.willEnterFullScreenNotification, NSWindow.willExitFullScreenNotification] {
            observers.append(center.addObserver(forName: name, object: nil, queue: .main) { _ in
                MainActor.assumeIsolated { transitioning = true; watch(true) }
            })
        }
        for name in [NSWindow.didEnterFullScreenNotification, NSWindow.didExitFullScreenNotification] {
            observers.append(center.addObserver(forName: name, object: nil, queue: .main) { _ in
                MainActor.assumeIsolated { transitioning = false; watch(false); paint() }
            })
        }
        // A theme change redraws the toolbar window in the system colour, sometimes after a single
        // repaint, so the same watch runs for a moment afterwards.
        appearanceObservation = NSApp.observe(\.effectiveAppearance) { _, _ in
            DispatchQueue.main.async {
                MainActor.assumeIsolated {
                    watch(true)
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1) {
                        MainActor.assumeIsolated { if !transitioning { watch(false); paint() } }
                    }
                }
            }
        }
    }

    private static var transitioning = false

    private static func watch(_ on: Bool) {
        if let watch = transitionWatch { CFRunLoopObserverInvalidate(watch); transitionWatch = nil }
        guard on else { return }
        let watch = CFRunLoopObserverCreateWithHandler(nil, CFRunLoopActivity.beforeWaiting.rawValue, true, 0) { _, _ in
            MainActor.assumeIsolated { paint() }
        }
        CFRunLoopAddObserver(CFRunLoopGetMain(), watch, .commonModes)
        transitionWatch = watch
        paint()
    }

    static func paint() {
        for window in NSApp.windows where String(describing: type(of: window)).contains("ToolbarFullScreenWindow") {
            guard let root = window.contentView?.superview ?? window.contentView,
                  let background = find("NSTitlebarBackgroundView", in: root).first else { continue }
            // This runs on every turn of the run loop during a transition, at the moment AppKit lays
            // out and draws. Setting a property, even to the same value, can mark the view for
            // layout again and start a nested layout pass, so each one is set only when it differs.
            for pocket in find("NSScrollPocket", in: background) where !pocket.isHidden { pocket.isHidden = true }
            let isDark = window.effectiveAppearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
            if !background.wantsLayer { background.wantsLayer = true }
            let colour = NSColor(KeyTheme.of(isDark ? .dark : .light).bar).cgColor
            if let layer = background.layer, layer.backgroundColor != colour { layer.backgroundColor = colour }
        }
    }

    private static func find(_ className: String, in view: NSView) -> [NSView] {
        (String(describing: type(of: view)) == className ? [view] : []) + view.subviews.flatMap { find(className, in: $0) }
    }
}
#endif
