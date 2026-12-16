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
        WindowGroup {
            RootView()
                .environment(model)
                #if os(macOS)
                // Below about 880 pt, Protection drops to the stacked iPhone layout; 920 keeps a margin.
                .frame(minWidth: 920, minHeight: 600)
                #endif
        }
        #if os(macOS)
        .defaultSize(width: 920, height: 700)
        .windowResizability(.contentMinSize)
        #endif
        #if os(iOS)
        .backgroundTask(.appRefresh(BackgroundRefresh.taskID)) {
            await FilterUpdater.updateIfStale(conversions: RuleCompiler.background)
            await BackgroundRefresh.schedule()
        }
        #endif
    }
}
