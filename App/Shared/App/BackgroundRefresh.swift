#if os(iOS)
import BackgroundTasks
import BestBlockCore

/// iOS app refresh: the daily filter update while the app isn't open.
enum BackgroundRefresh {
    /// Must match `BGTaskSchedulerPermittedIdentifiers` in project.yml.
    static let taskID = "\(BestBlock.bundlePrefix).refresh"

    static func schedule() async {
        let request = BGAppRefreshTaskRequest(identifier: taskID)
        request.earliestBeginDate = Date(timeIntervalSinceNow: 12 * 3600)
        try? BGTaskScheduler.shared.submit(request)
    }
}
#endif
