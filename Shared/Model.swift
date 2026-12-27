import Foundation

struct PortProcess: Codable, Hashable {
    let pid: Int32
    /// Start time; guards against killing a different process that reused the pid.
    let started: UInt64
}

/// One row: a port and the processes sharing it (e.g. a dev server and its reload worker).
struct PortEntry: Codable, Hashable {
    let port: Int
    let name: String
    let isSystem: Bool
    var processes: [PortProcess]
    var usage: PortUsage?

    func isSameRow(as other: PortEntry?) -> Bool {
        port == other?.port && name == other?.name
    }
}

/// The sandbox redirects the usual home folder lookups, so ask the user database.
let realHome = getpwuid(getuid()).map { String(cString: $0.pointee.pw_dir) } ?? NSHomeDirectory()

struct Snapshot: Codable {
    var date: Date
    var entries: [PortEntry]
    var message: String?
    /// Row that ignored a normal quit request, so the widget offers a force quit.
    var stuck: PortEntry?

    /// Written by the app; the sandboxed widget may only read it (see Widget.entitlements).
    private static let fileURL = URL(fileURLWithPath: realHome)
        .appendingPathComponent("Library/Application Support/PortsMonitor/snapshot.json")

    static func load() -> Snapshot? {
        guard let data = try? Data(contentsOf: fileURL) else { return nil }
        return try? JSONDecoder().decode(Snapshot.self, from: data)
    }

    func save() throws {
        let url = Self.fileURL
        try FileManager.default.createDirectory(
            at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try JSONEncoder().encode(self).write(to: url, options: .atomic)
    }
}
