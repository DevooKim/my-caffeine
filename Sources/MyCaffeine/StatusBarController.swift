import AppKit
import Combine

/// 메뉴 막대 아이콘. 좌클릭은 메뉴, 우클릭(또는 control-클릭)은 켜기/끄기.
@MainActor
final class StatusBarController: NSObject {
    private static let presets: [(label: String, seconds: TimeInterval)] = [
        ("15분", 15 * 60),
        ("30분", 30 * 60),
        ("1시간", 60 * 60),
        ("2시간", 2 * 60 * 60),
        ("5시간", 5 * 60 * 60),
    ]

    private let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    private let sleep: SleepManager
    private let loginItem: LoginItem
    private let openSchedules: () -> Void
    private var cancellable: AnyCancellable?

    init(sleep: SleepManager, loginItem: LoginItem, openSchedules: @escaping () -> Void) {
        self.sleep = sleep
        self.loginItem = loginItem
        self.openSchedules = openSchedules
        super.init()

        if let button = statusItem.button {
            button.target = self
            button.action = #selector(clicked)
            button.sendAction(on: [.leftMouseUp, .rightMouseUp])
        }
        cancellable = sleep.$isActive.sink { [weak self] active in
            self?.updateIcon(active: active)
        }
    }

    private func updateIcon(active: Bool) {
        let name = active ? "cup.and.saucer.fill" : "cup.and.saucer"
        let image = NSImage(systemSymbolName: name, accessibilityDescription: "MyCaffeine")
        image?.isTemplate = true
        statusItem.button?.image = image
        statusItem.button?.toolTip = active ? "잠자기 방지 켜짐" : "잠자기 방지 꺼짐"
    }

    @objc private func clicked() {
        let event = NSApp.currentEvent
        if event?.type == .rightMouseUp || event?.modifierFlags.contains(.control) == true {
            sleep.toggle()
        } else {
            // 메뉴를 잠깐 붙였다 떼어야 우클릭 액션이 계속 버튼으로 들어온다.
            statusItem.menu = buildMenu()
            statusItem.button?.performClick(nil)
            statusItem.menu = nil
        }
    }

    private func buildMenu() -> NSMenu {
        let menu = NSMenu()

        let status = NSMenuItem(title: statusText, action: nil, keyEquivalent: "")
        status.isEnabled = false
        menu.addItem(status)
        menu.addItem(.separator())

        let sleep = self.sleep
        if sleep.isActive {
            menu.addItem(ActionItem("끄기") { sleep.stop() })
        } else {
            menu.addItem(ActionItem("켜기 (끌 때까지)") { sleep.start() })
        }

        let timed = NSMenuItem(title: "시간 지정", action: nil, keyEquivalent: "")
        let timedMenu = NSMenu()
        for preset in Self.presets {
            timedMenu.addItem(ActionItem(preset.label) { sleep.start(duration: preset.seconds) })
        }
        timed.submenu = timedMenu
        menu.addItem(timed)

        let openSchedules = self.openSchedules
        menu.addItem(ActionItem("스케줄…") { openSchedules() })
        menu.addItem(.separator())

        menu.addItem(ActionItem("디스플레이 잠자기 허용", checked: sleep.allowDisplaySleep) {
            sleep.allowDisplaySleep.toggle()
        })
        menu.addItem(ActionItem("앱 시작 시 자동으로 켜기", checked: sleep.activateOnLaunch) {
            sleep.activateOnLaunch.toggle()
        })
        let loginItem = self.loginItem
        menu.addItem(ActionItem("로그인 시 실행", checked: loginItem.isEnabled) {
            loginItem.setEnabled(!loginItem.isEnabled)
        })
        menu.addItem(.separator())

        menu.addItem(ActionItem("종료", key: "q") { NSApp.terminate(nil) })
        return menu
    }

    private var statusText: String {
        guard sleep.isActive else { return "잠자기 방지 꺼짐" }
        if sleep.source == .schedule { return "잠자기 방지 켜짐 · 스케줄" }
        guard let end = sleep.endDate else { return "잠자기 방지 켜짐" }
        return "잠자기 방지 켜짐 · \(end.formatted(date: .omitted, time: .shortened))까지"
    }
}

/// 클로저로 동작하는 메뉴 항목.
private final class ActionItem: NSMenuItem {
    private let handler: () -> Void

    init(_ title: String, key: String = "", checked: Bool = false, handler: @escaping () -> Void) {
        self.handler = handler
        super.init(title: title, action: #selector(fire), keyEquivalent: key)
        target = self
        state = checked ? .on : .off
    }

    required init(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    @objc private func fire() { handler() }
}
