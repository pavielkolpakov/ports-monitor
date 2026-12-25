enum PortFilter {
    /// Dev servers usually take the next free port when theirs is busy.
    static let fallbackCount = 10

    static func parse(_ text: String, fallbacks: Bool) -> Set<Int> {
        let ports = text.split { !$0.isNumber }.compactMap { Int($0) }.filter { (1...65535).contains($0) }
        return Set(ports.flatMap { $0...min($0 + (fallbacks ? fallbackCount : 0), 65535) })
    }

    /// System services go last so they don't push dev servers out of a small widget.
    static func rows(_ entries: [PortEntry], monitored: Set<Int>) -> [PortEntry] {
        let shown = monitored.isEmpty ? entries : entries.filter { monitored.contains($0.port) }
        return shown.filter { !$0.isSystem } + shown.filter(\.isSystem)
    }
}
