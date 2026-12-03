import Combine
import AppKit

/// "이 요일들에, 이 시각부터 이 시각까지 켜기" 한 건.
struct Schedule: Codable, Identifiable, Equatable {
    var id = UUID()
    var isEnabled = true
    /// Calendar 기준 요일 (1 = 일요일 … 7 = 토요일). 시작 시각이 속한 요일이다.
    var weekdays: Set<Int> = [2, 3, 4, 5, 6]
    /// 자정부터의 분.
    var startMinutes = 9 * 60
    var endMinutes = 18 * 60

    /// 종료가 시작보다 이르거나 같으면 다음 날로 넘어가는 구간으로 본다.
    func contains(_ date: Date, calendar: Calendar = .current) -> Bool {
        let parts = calendar.dateComponents([.weekday, .hour, .minute], from: date)
        guard let weekday = parts.weekday, let hour = parts.hour, let minute = parts.minute
        else { return false }
        let now = hour * 60 + minute

        if startMinutes < endMinutes {
            return weekdays.contains(weekday) && now >= startMinutes && now < endMinutes
        }
        let yesterday = weekday == 1 ? 7 : weekday - 1
        return (weekdays.contains(weekday) && now >= startMinutes)
            || (weekdays.contains(yesterday) && now < endMinutes)
    }
}

@MainActor
final class ScheduleStore: ObservableObject {
    private static let key = "schedules"

    @Published var schedules: [Schedule] {
        didSet {
            guard schedules != oldValue else { return }
            if let data = try? JSONEncoder().encode(schedules) {
                UserDefaults.standard.set(data, forKey: Self.key)
            }
        }
    }

    init() {
        if let data = UserDefaults.standard.data(forKey: Self.key),
           let saved = try? JSONDecoder().decode([Schedule].self, from: data) {
            schedules = saved
        } else {
            schedules = []
        }
    }

    func add() { schedules.append(Schedule()) }

    func remove(id: Schedule.ID) { schedules.removeAll { $0.id == id } }

    func isInSchedule(at date: Date = Date()) -> Bool {
        schedules.contains { $0.isEnabled && $0.contains(date) }
    }
}

/// 스케줄 구간에 들어가면 켜고, 나오면 (스케줄이 켠 경우에만) 끈다.
/// 구간 경계에서만 동작하므로, 구간 도중에 수동으로 끄면 다음 구간까지 꺼진 채로 있는다.
@MainActor
final class Scheduler {
    private let sleep: SleepManager
    private let store: ScheduleStore
    private var wasInSchedule = false
    private var timer: Timer?
    private var cancellables: Set<AnyCancellable> = []

    init(sleep: SleepManager, store: ScheduleStore) {
        self.sleep = sleep
        self.store = store

        let timer = Timer(timeInterval: 15, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.evaluate() }
        }
        timer.tolerance = 3
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer

        store.$schedules
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in self?.evaluate() }
            .store(in: &cancellables)

        NSWorkspace.shared.notificationCenter
            .publisher(for: NSWorkspace.didWakeNotification)
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in self?.evaluate() }
            .store(in: &cancellables)

        evaluate()
    }

    private func evaluate() {
        let inSchedule = store.isInSchedule()
        defer { wasInSchedule = inSchedule }

        if inSchedule, !wasInSchedule {
            if !sleep.isActive { sleep.start(source: .schedule) }
        } else if !inSchedule, wasInSchedule {
            if sleep.isActive, sleep.source == .schedule { sleep.stop() }
        }
    }
}
