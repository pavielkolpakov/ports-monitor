import Foundation
import OSLog
import WidgetKit

/// Work done by the containing (non-sandboxed) app. It quits shortly after the last job ends.
@MainActor
enum Helper {
    struct Outcome {
        var message: String?
        var stuck: PortEntry?
    }

    static let log = Logger(subsystem: "dev.portsmonitor", category: "helper")
    static var jobsStarted = 0
    private static var running = 0

    static func run(_ name: String, _ job: () async throws -> Outcome) async {
        jobsStarted += 1
        running += 1
        let start = ContinuousClock.now
        log.notice("\(name, privacy: .public) started in \(Bundle.main.bundleIdentifier ?? "?", privacy: .public)")
        do {
            let outcome = try await job()
            let entries = try await PortScanner.addUsage(to: PortScanner.scan())
            try Snapshot(date: .now, entries: entries, message: outcome.message, stuck: outcome.stuck).save()
            log.notice("\(name, privacy: .public) ok: \(entries.count) ports, \(outcome.message ?? "-", privacy: .public), \(String(describing: ContinuousClock.now - start), privacy: .public)")
        } catch {
            log.error("\(name, privacy: .public) failed: \(String(describing: error), privacy: .public)")
        }
        WidgetCenter.shared.reloadAllTimelines()
        running -= 1
        quitWhenIdle()
    }

    private static func quitWhenIdle() {
        guard Bundle.main.bundleURL.pathExtension == "app" else { return }
        let seen = jobsStarted
        Task {
            try? await Task.sleep(for: .seconds(1))
            guard running == 0, jobsStarted == seen else { return }
            log.notice("idle, quitting")
            exit(0)
        }
    }

    /// Signals only those processes in the row that still own the port.
    static func kill(_ row: PortEntry, force: Bool) async throws -> Outcome {
        func current() throws -> PortEntry? { try PortScanner.scan().first { $0.isSameRow(as: row) } }
        func remaining() throws -> [PortProcess] { try current()?.processes.filter(row.processes.contains) ?? [] }

        let targets = try remaining()
        guard !targets.isEmpty else { return Outcome(message: "Port \(row.port) had already changed") }
        for target in targets where Darwin.kill(target.pid, force ? SIGKILL : SIGTERM) != 0 && errno == EPERM {
            return Outcome(message: "Not allowed to stop port \(row.port)")
        }
        for _ in 0..<20 {
            try await Task.sleep(for: .milliseconds(100))
            guard try remaining().isEmpty else { continue }
            let restarted = try current() != nil
            return Outcome(message: restarted ? "Port \(row.port) restarted by itself" : "Stopped port \(row.port)")
        }
        return Outcome(message: "Port \(row.port) didn't quit", stuck: row)
    }
}
