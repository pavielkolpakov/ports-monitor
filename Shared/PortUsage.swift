import Darwin
import Foundation

struct PortUsage: Codable, Hashable {
    /// Percent of one core, like Activity Monitor, so it can exceed 100.
    let cpu: Double
    let memory: UInt64

    var summary: String {
        let megabytes = Double(memory) / 1_048_576
        let size = megabytes < 1000 ? "\(Int(megabytes.rounded())) MB" : String(format: "%.1f GB", megabytes / 1024)
        return "\(Int(cpu.rounded()))% · \(size)"
    }
}

extension PortScanner {
    /// CPU usage needs two readings, so this waits briefly between them.
    static func addUsage(to rows: [PortEntry]) async throws -> [PortEntry] {
        let pids = Set(rows.flatMap(\.processes).map(\.pid))
        func read() -> [pid_t: (time: UInt64, cpu: UInt64, memory: UInt64)] {
            Dictionary(uniqueKeysWithValues: pids.compactMap { pid in
                resources(pid).map { (pid, (mach_absolute_time(), $0.cpu, $0.memory)) }
            })
        }
        let before = read()
        try await Task.sleep(for: .milliseconds(250))
        let after = read()

        return rows.map { row in
            let samples = row.processes.compactMap { process -> (cpu: Double, memory: UInt64)? in
                guard let old = before[process.pid], let new = after[process.pid], new.cpu >= old.cpu else { return nil }
                return (Double(new.cpu - old.cpu) / Double(new.time - old.time) * 100, new.memory)
            }
            var row = row
            if !samples.isEmpty {
                row.usage = PortUsage(cpu: samples.map(\.cpu).reduce(0, +), memory: samples.map(\.memory).reduce(0, +))
            }
            return row
        }
    }

    /// CPU time is in the same units as mach_absolute_time().
    private static func resources(_ pid: pid_t) -> (cpu: UInt64, memory: UInt64)? {
        var info = rusage_info_v4()
        let result = withUnsafeMutablePointer(to: &info) {
            $0.withMemoryRebound(to: rusage_info_t?.self, capacity: 1) { proc_pid_rusage(pid, RUSAGE_INFO_V4, $0) }
        }
        return result == 0 ? (info.ri_user_time + info.ri_system_time, info.ri_phys_footprint) : nil
    }
}
