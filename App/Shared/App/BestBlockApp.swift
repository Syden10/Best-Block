import BestBlockKit
import SwiftUI

@main
struct BestBlockApp: App {
    @State private var model: AppModel

    init() {
        #if DEBUG && os(macOS)
        Snapshot.prepare()
        #endif
        _model = State(initialValue: AppModel())
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(model)
                #if os(macOS)
                .frame(minWidth: 680, idealWidth: 760, minHeight: 600, idealHeight: 700)
                #endif
        }
        #if os(macOS)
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
