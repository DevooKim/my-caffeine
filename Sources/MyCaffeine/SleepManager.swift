import Foundation
import IOKit.pwr_mgt

/// IOKit 전원 어서션으로 유휴 잠자기를 막는다.
@MainActor
final class SleepManager: ObservableObject {
    enum Source { case manual, schedule }

    @Published private(set) var isActive = false
    /// 누가 켰는지. 스케줄이 켠 것만 스케줄 종료 시 자동으로 꺼진다.
    @Published private(set) var source: Source = .manual
    /// nil이면 무기한.
    @Published private(set) var endDate: Date?

    /// true면 시스템 잠자기만 막고 디스플레이는 꺼지도록 둔다.
    @Published var allowDisplaySleep: Bool {
        didSet {
            UserDefaults.standard.set(allowDisplaySleep, forKey: Keys.allowDisplaySleep)
            if isActive { acquireAssertion() }
        }
    }

    @Published var activateOnLaunch: Bool {
        didSet { UserDefaults.standard.set(activateOnLaunch, forKey: Keys.activateOnLaunch) }
    }

    private enum Keys {
        static let allowDisplaySleep = "allowDisplaySleep"
        static let activateOnLaunch = "activateOnLaunch"
    }

    private var assertionID: IOPMAssertionID = IOPMAssertionID(kIOPMNullAssertionID)
    private var timerTask: Task<Void, Never>?

    init() {
        let defaults = UserDefaults.standard
        allowDisplaySleep = defaults.bool(forKey: Keys.allowDisplaySleep)
        activateOnLaunch = defaults.bool(forKey: Keys.activateOnLaunch)
        if activateOnLaunch { start() }
    }

    /// duration이 nil이면 끌 때까지 유지한다.
    func start(duration: TimeInterval? = nil, source: Source = .manual) {
        timerTask?.cancel()
        timerTask = nil

        guard acquireAssertion() else {
            isActive = false
            endDate = nil
            return
        }
        isActive = true
        self.source = source

        if let duration {
            endDate = Date().addingTimeInterval(duration)
            timerTask = Task { [weak self] in
                try? await Task.sleep(for: .seconds(duration))
                guard !Task.isCancelled else { return }
                self?.stop()
            }
        } else {
            endDate = nil
        }
    }

    func toggle() {
        if isActive { stop() } else { start() }
    }

    func stop() {
        timerTask?.cancel()
        timerTask = nil
        releaseAssertion()
        isActive = false
        endDate = nil
    }

    @discardableResult
    private func acquireAssertion() -> Bool {
        releaseAssertion()
        let type = allowDisplaySleep
            ? kIOPMAssertionTypePreventUserIdleSystemSleep
            : kIOPMAssertionTypePreventUserIdleDisplaySleep
        var id = IOPMAssertionID(kIOPMNullAssertionID)
        let result = IOPMAssertionCreateWithName(
            type as CFString,
            IOPMAssertionLevel(kIOPMAssertionLevelOn),
            "MyCaffeine keeping the Mac awake" as CFString,
            &id
        )
        guard result == kIOReturnSuccess else { return false }
        assertionID = id
        return true
    }

    private func releaseAssertion() {
        guard assertionID != IOPMAssertionID(kIOPMNullAssertionID) else { return }
        IOPMAssertionRelease(assertionID)
        assertionID = IOPMAssertionID(kIOPMNullAssertionID)
    }
}
