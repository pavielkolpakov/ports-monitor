import AppKit

@main
enum Main {
    @MainActor static func main() {
        let delegate = AppDelegate()
        NSApplication.shared.delegate = delegate
        withExtendedLifetime(delegate) { NSApplication.shared.run() }
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        Helper.log.notice("app launched")
        // Opened by hand rather than by a widget button: refresh once, then quit.
        Task {
            try? await Task.sleep(for: .seconds(2))
            if Helper.jobsStarted == 0 { await Helper.run("launch refresh") { .init() } }
        }
    }

    // Clicking the widget outside its buttons opens its widgetURL.
    func application(_ application: NSApplication, open urls: [URL]) {
        Task { await Helper.run("click refresh") { .init() } }
    }
}
