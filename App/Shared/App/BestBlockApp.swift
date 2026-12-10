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
            await FilterUpdater.updateIfStale()
            await BackgroundRefresh.schedule()
        }
        #endif
    }
}

#if os(iOS)
import BackgroundTasks

enum BackgroundRefresh {
    static let taskID = "com.nicovazquez.BestBlock.refresh"

    static func schedule() async {
        let request = BGAppRefreshTaskRequest(identifier: taskID)
        request.earliestBeginDate = Date(timeIntervalSinceNow: 12 * 3600)
        try? BGTaskScheduler.shared.submit(request)
    }
}
#endif
