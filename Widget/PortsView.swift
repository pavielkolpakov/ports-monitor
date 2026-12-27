import AppIntents
import SwiftUI
import WidgetKit

struct PortsEntry: TimelineEntry {
    let date: Date
    var snapshot: Snapshot?
    var monitored: Set<Int> = []
    var confirming: PortEntry?
    var limit = 4
}

struct PortsView: View {
    let entry: PortsEntry

    var body: some View {
        let rows = PortFilter.rows(entry.snapshot?.entries ?? [], monitored: entry.monitored)
        VStack(alignment: .leading, spacing: 5) {
            HStack {
                Text("Ports").font(.headline)
                if let date = entry.snapshot?.date {
                    Text(date, style: .time).font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                Button(intent: RefreshIntent()) { pill(Image(systemName: "arrow.clockwise")) }
                    .accessibilityLabel("Refresh")
            }
            if rows.isEmpty {
                Text(entry.snapshot == nil ? "Press refresh to scan" : "No monitored ports in use")
                    .font(.caption).foregroundStyle(.secondary)
            }
            ForEach(rows.prefix(entry.limit), id: \.self) { row in
                HStack {
                    Text(verbatim: "\(row.port)").font(.callout.monospacedDigit().bold())
                    Text(row.name).font(.callout).lineLimit(1).truncationMode(.middle).foregroundStyle(.secondary)
                    Spacer()
                    if let usage = row.usage {
                        Text(verbatim: usage.summary).font(.caption2.monospacedDigit()).foregroundStyle(.secondary).fixedSize()
                    }
                    stopButton(row)
                }
            }
            Spacer(minLength: 0)
            HStack {
                Text(entry.snapshot?.message ?? "")
                Spacer()
                if rows.count > entry.limit { Text("+\(rows.count - entry.limit) more") }
            }
            .font(.caption2).foregroundStyle(.secondary).lineLimit(1)
        }
        .buttonStyle(.plain)
        .containerBackground(.background, for: .widget)
        .widgetURL(URL(string: "portsmonitor://refresh"))
    }

    @ViewBuilder private func stopButton(_ row: PortEntry) -> some View {
        if row.isSameRow(as: entry.snapshot?.stuck) {
            Button(intent: KillIntent(row, force: true)) { pill(Text("Force quit"), .red) }
        } else if row.isSameRow(as: entry.confirming) {
            Button(intent: KillIntent(row, force: false)) { pill(Text("Stop?"), .red) }
        } else {
            Button(intent: AskToStopIntent(row)) { pill(Image(systemName: "xmark")) }
                .accessibilityLabel("Stop \(row.name)")
        }
    }

    private func pill(_ label: some View, _ color: Color = .secondary) -> some View {
        label.font(.caption.bold()).foregroundStyle(color)
            .frame(minWidth: 26, minHeight: 19).padding(.horizontal, 4)
            .background(color.opacity(0.18), in: Capsule())
            .contentShape(Capsule())
    }
}
