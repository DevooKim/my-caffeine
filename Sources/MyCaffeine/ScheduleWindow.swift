import AppKit
import SwiftUI

@MainActor
final class ScheduleWindowController {
    private let window: NSWindow

    init(store: ScheduleStore) {
        window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 600, height: 320),
            styleMask: [.titled, .closable, .resizable],
            backing: .buffered,
            defer: false
        )
        window.title = "스케줄"
        window.isReleasedWhenClosed = false
        window.contentViewController = NSHostingController(rootView: ScheduleListView(store: store))
        window.setContentSize(NSSize(width: 600, height: 320))
        window.center()
    }

    func show() {
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
    }
}

struct ScheduleListView: View {
    @ObservedObject var store: ScheduleStore

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    if store.schedules.isEmpty {
                        Text("등록된 스케줄이 없습니다.")
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity, alignment: .center)
                            .padding(.top, 40)
                    }
                    ForEach(store.schedules) { schedule in
                        ScheduleRow(
                            schedule: binding(for: schedule),
                            onDelete: { store.remove(id: schedule.id) }
                        )
                    }
                }
                .padding()
            }
            Divider()
            HStack {
                Button("스케줄 추가") { store.add() }
                Spacer()
                Text("종료 시각이 시작보다 이르면 다음 날까지 이어집니다.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            .padding()
        }
        .frame(minWidth: 600, minHeight: 220)
    }

    /// id로 찾아 쓰는 바인딩. 삭제 직후에도 인덱스 오류가 나지 않는다.
    private func binding(for schedule: Schedule) -> Binding<Schedule> {
        Binding(
            get: { store.schedules.first { $0.id == schedule.id } ?? schedule },
            set: { newValue in
                if let index = store.schedules.firstIndex(where: { $0.id == schedule.id }) {
                    store.schedules[index] = newValue
                }
            }
        )
    }
}

struct ScheduleRow: View {
    /// 월요일부터 표시. 값은 Calendar 요일 번호.
    private static let weekdays: [(label: String, value: Int)] = [
        ("월", 2), ("화", 3), ("수", 4), ("목", 5), ("금", 6), ("토", 7), ("일", 1),
    ]

    let schedule: Binding<Schedule>
    let onDelete: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            Toggle("사용", isOn: schedule.isEnabled)
                .labelsHidden()

            HStack(spacing: 2) {
                ForEach(Self.weekdays, id: \.value) { day in
                    Toggle(day.label, isOn: weekdayBinding(day.value))
                        .toggleStyle(.button)
                }
            }
            .fixedSize()

            DatePicker("시작", selection: timeBinding(\.startMinutes), displayedComponents: .hourAndMinute)
                .labelsHidden()
                .fixedSize()
            Text("~")
            DatePicker("종료", selection: timeBinding(\.endMinutes), displayedComponents: .hourAndMinute)
                .labelsHidden()
                .fixedSize()

            Spacer()

            Button(role: .destructive, action: onDelete) {
                Image(systemName: "trash")
            }
            .help("스케줄 삭제")
        }
    }

    private func weekdayBinding(_ day: Int) -> Binding<Bool> {
        Binding(
            get: { schedule.wrappedValue.weekdays.contains(day) },
            set: { on in
                if on {
                    schedule.wrappedValue.weekdays.insert(day)
                } else {
                    schedule.wrappedValue.weekdays.remove(day)
                }
            }
        )
    }

    private func timeBinding(_ keyPath: WritableKeyPath<Schedule, Int>) -> Binding<Date> {
        let calendar = Calendar.current
        return Binding(
            get: {
                let minutes = schedule.wrappedValue[keyPath: keyPath]
                return calendar.date(
                    bySettingHour: minutes / 60, minute: minutes % 60, second: 0, of: Date()
                ) ?? Date()
            },
            set: { date in
                let parts = calendar.dateComponents([.hour, .minute], from: date)
                schedule.wrappedValue[keyPath: keyPath] = (parts.hour ?? 0) * 60 + (parts.minute ?? 0)
            }
        )
    }
}
