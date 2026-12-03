import AppKit

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let sleep = SleepManager()
    private let loginItem = LoginItem()
    private let scheduleStore = ScheduleStore()
    private var scheduler: Scheduler?
    private var statusBar: StatusBarController?
    private var scheduleWindow: ScheduleWindowController?

    func applicationDidFinishLaunching(_ notification: Notification) {
        scheduler = Scheduler(sleep: sleep, store: scheduleStore)
        statusBar = StatusBarController(
            sleep: sleep,
            loginItem: loginItem,
            openSchedules: { [weak self] in self?.showSchedules() }
        )
        if CommandLine.arguments.contains("--schedules") { showSchedules() }
    }

    private func showSchedules() {
        if scheduleWindow == nil {
            scheduleWindow = ScheduleWindowController(store: scheduleStore)
        }
        scheduleWindow?.show()
    }
}
