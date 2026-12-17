import BestBlockKit
import SwiftUI

@main
struct BestBlockApp: App {
    @State private var model: AppModel
    #if os(macOS)
    @NSApplicationDelegateAdaptor(FullScreenMenu.self) private var fullScreenMenu
    #endif

    init() {
        #if DEBUG && os(macOS)
        Snapshot.prepare()
        #endif
        #if DEBUG
        StoreDemo.prepare()
        #endif
        _model = State(initialValue: AppModel())
    }

    var body: some Scene {
        #if os(macOS)
        // One window, not a WindowGroup: a group opens a new window for every URL the app is sent,
        // so the toolbar popup's Open Best Block (bestblock://open) stacked a second copy on top.
        // A single Window is brought to the front instead, or reopened if it was closed.
        Window("Best Block", id: "main") { content }
            .defaultSize(width: 920, height: 700)
            .windowResizability(.contentMinSize)
        #else
        WindowGroup { content }
            .backgroundTask(.appRefresh(BackgroundRefresh.taskID)) {
                await FilterUpdater.updateIfStale(conversions: RuleCompiler.background)
                await BackgroundRefresh.schedule()
            }
        #endif
    }

    private var content: some View {
        RootView()
            .environment(model)
            #if os(macOS)
            // Below about 880 pt, Protection drops to the stacked iPhone layout; 920 keeps a margin.
            .frame(minWidth: 920, minHeight: 600)
            #endif
    }
}
