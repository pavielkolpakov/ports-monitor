import Darwin
import Foundation

enum PortScanner {
    /// Listening TCP ports owned by processes the current user can inspect.
    static func scan() throws -> [PortEntry] {
        var pids = [pid_t](repeating: 0, count: 20_000)
        let bytes = proc_listpids(UInt32(PROC_ALL_PIDS), 0, &pids, Int32(pids.count * MemoryLayout<pid_t>.size))
        guard bytes > 0 else { throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EPERM) }

        var rows: [PortEntry] = []
        for pid in pids.prefix(Int(bytes) / MemoryLayout<pid_t>.size) where pid > 0 {
            let ports = listeningPorts(of: pid)
            guard !ports.isEmpty, let process = process(pid) else { continue }
            let path = executablePath(pid)
            let name = displayName(path: path, folder: workingDirectory(pid))
            let isSystem = path.hasPrefix("/System/") || path.hasPrefix("/usr/libexec/")
            for port in ports {
                let row = PortEntry(port: port, name: name, isSystem: isSystem, processes: [process])
                if let index = rows.firstIndex(where: { $0.isSameRow(as: row) }) {
                    rows[index].processes.append(process)
                } else {
                    rows.append(row)
                }
            }
        }
        return rows.sorted { ($0.port, $0.name) < ($1.port, $1.name) }
    }

    /// "Docker" for apps, "node · my-project" for command line tools run from a project folder.
    static func displayName(path: String, folder: String) -> String {
        var parts = path.split(separator: "/").map(String.init)
        // Python ships inside its own Python.app (sometimes inside Xcode.app); treat it as a tool.
        let isPython = path.range(of: #"/Python3?\.framework/"#, options: .regularExpression) != nil
        if !isPython, let app = parts.first(where: { $0.hasSuffix(".app") }) {
            return String(app.dropLast(4))
        }
        // Some tools name the binary after its version, e.g. claude/versions/2.1.0.
        while parts.count > 1, let last = parts.last, last == "versions" || !last.contains(where: \.isLetter) {
            parts.removeLast()
        }
        let tool = parts.last ?? "unknown"
        guard folder.hasPrefix(realHome + "/") else { return tool }
        return "\(tool) · \(URL(fileURLWithPath: folder).lastPathComponent)"
    }

    private static func listeningPorts(of pid: pid_t) -> Set<Int> {
        let size = proc_pidinfo(pid, PROC_PIDLISTFDS, 0, nil, 0)
        guard size > 0 else { return [] }
        let stride = MemoryLayout<proc_fdinfo>.stride
        var fds = [proc_fdinfo](repeating: proc_fdinfo(), count: Int(size) / stride)
        let used = proc_pidinfo(pid, PROC_PIDLISTFDS, 0, &fds, size)
        guard used > 0 else { return [] }

        var ports = Set<Int>()
        for fd in fds.prefix(Int(used) / stride) where fd.proc_fdtype == UInt32(PROX_FDTYPE_SOCKET) {
            var socket = socket_fdinfo()
            let expected = Int32(MemoryLayout<socket_fdinfo>.size)
            guard proc_pidfdinfo(pid, fd.proc_fd, PROC_PIDFDSOCKETINFO, &socket, expected) == expected,
                  socket.psi.soi_kind == Int32(SOCKINFO_TCP),
                  socket.psi.soi_proto.pri_tcp.tcpsi_state == Int32(TSI_S_LISTEN)
            else { continue }
            let raw = UInt16(truncatingIfNeeded: socket.psi.soi_proto.pri_tcp.tcpsi_ini.insi_lport)
            ports.insert(Int(UInt16(bigEndian: raw)))
        }
        return ports
    }

    private static func process(_ pid: pid_t) -> PortProcess? {
        var info = proc_bsdinfo()
        let size = Int32(MemoryLayout<proc_bsdinfo>.size)
        guard proc_pidinfo(pid, PROC_PIDTBSDINFO, 0, &info, size) == size else { return nil }
        return PortProcess(pid: pid, started: info.pbi_start_tvsec * 1_000_000 + info.pbi_start_tvusec)
    }

    private static func executablePath(_ pid: pid_t) -> String {
        var path = [CChar](repeating: 0, count: 4096)
        return proc_pidpath(pid, &path, UInt32(path.count)) > 0 ? String(cString: path) : ""
    }

    private static func workingDirectory(_ pid: pid_t) -> String {
        var info = proc_vnodepathinfo()
        let size = Int32(MemoryLayout<proc_vnodepathinfo>.size)
        guard proc_pidinfo(pid, PROC_PIDVNODEPATHINFO, 0, &info, size) == size else { return "" }
        return withUnsafeBytes(of: &info.pvi_cdir.vip_path) {
            String(decoding: $0.prefix { $0 != 0 }, as: UTF8.self)
        }
    }
}
