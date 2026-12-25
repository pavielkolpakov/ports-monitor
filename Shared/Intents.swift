import AppIntents
import Foundation

// openAppWhenRun makes the system run perform() in the app instead of the sandboxed widget.
struct RefreshIntent: AppIntent {
    static let title: LocalizedStringResource = "Refresh Ports"
    static let openAppWhenRun = true

    func perform() async throws -> some IntentResult {
        await Helper.run("refresh") { .init() }
        return .result()
    }
}

struct KillIntent: AppIntent {
    static let title: LocalizedStringResource = "Stop Process on Port"
    static let openAppWhenRun = true
    static let isDiscoverable = false

    /// JSON-encoded PortEntry, so the app can check it is still the same process.
    @Parameter(title: "Row") var row: String
    @Parameter(title: "Force") var force: Bool

    init() {}
    init(_ entry: PortEntry, force: Bool) {
        row = (try? JSONEncoder().encode(entry)).map { String(decoding: $0, as: UTF8.self) } ?? ""
        self.force = force
    }

    func perform() async throws -> some IntentResult {
        let entry = try JSONDecoder().decode(PortEntry.self, from: Data(row.utf8))
        await Helper.run("\(force ? "force kill" : "kill") \(entry.port)") {
            try await Helper.kill(entry, force: force)
        }
        return .result()
    }
}
