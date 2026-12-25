import AppIntents
import Foundation

/// The row waiting for a second click. Stored in the widget's own sandbox.
struct Confirmation: Codable {
    static let lifetime: TimeInterval = 5
    private static let key = "confirmation"

    let row: PortEntry
    let date: Date
    var expires: Date { date.addingTimeInterval(Self.lifetime) }

    static func load() -> Confirmation? {
        UserDefaults.standard.data(forKey: key).flatMap { try? JSONDecoder().decode(Confirmation.self, from: $0) }
    }
    func save() {
        UserDefaults.standard.set(try? JSONEncoder().encode(self), forKey: Self.key)
    }
}

/// Runs inside the widget; it only changes what the row shows.
struct AskToStopIntent: AppIntent {
    static let title: LocalizedStringResource = "Ask to Stop"
    static let isDiscoverable = false

    @Parameter(title: "Row") var row: String

    init() {}
    init(_ entry: PortEntry) {
        row = (try? JSONEncoder().encode(entry)).map { String(decoding: $0, as: UTF8.self) } ?? ""
    }

    func perform() async throws -> some IntentResult {
        Confirmation(row: try JSONDecoder().decode(PortEntry.self, from: Data(row.utf8)), date: .now).save()
        return .result()
    }
}
