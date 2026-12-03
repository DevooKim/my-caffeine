import AppKit

// 주의: Xcode 없이 Command Line Tools만으로 빌드하므로 SwiftUI의 @State(매크로)는 쓸 수 없다.
// 상태는 모두 ObservableObject에 둔다.
@main
@MainActor
enum MyCaffeineApp {
    static func main() {
        let app = NSApplication.shared
        let delegate = AppDelegate()
        app.delegate = delegate
        app.setActivationPolicy(.accessory)
        app.run()
    }
}
