import AppIntents
import SwiftUI
import WidgetKit

struct PortsConfiguration: WidgetConfigurationIntent {
    static let title: LocalizedStringResource = "Monitored Ports"

    /// 3000 React, Next.js, Rails, Axum · 4173/5173 Vite (JS/TS) · 4200 Angular · 4567 Sinatra
    /// 5000 Flask · 5037 adb · 5554 Android emulator · 8000 FastAPI, Django, Rocket
    /// 8080 Spring, Tomcat, Actix, webpack (8081 Metro) · 9292 Rack
    @Parameter(
        title: "Ports (empty = all)",
        default: "3000, 4173, 4200, 4567, 5000, 5037, 5173, 5554, 8000, 8080, 9292")
    var ports: String?

    @Parameter(title: "Also watch the next 10 ports", default: true)
    var fallbacks: Bool
}

struct Provider: AppIntentTimelineProvider {
    func placeholder(in context: Context) -> PortsEntry {
        PortsEntry(date: .now)
    }
    func snapshot(for configuration: PortsConfiguration, in context: Context) async -> PortsEntry {
        PortsEntry(
            date: .now,
            snapshot: Snapshot.load(),
            monitored: PortFilter.parse(configuration.ports ?? "", fallbacks: configuration.fallbacks),
            limit: context.family == .systemLarge ? 11 : 4)
    }
    func timeline(for configuration: PortsConfiguration, in context: Context) async -> Timeline<PortsEntry> {
        let entry = await snapshot(for: configuration, in: context)
        // A confirmation ends after a few seconds, or as soon as the list is refreshed.
        guard let confirmation = Confirmation.load(), confirmation.expires > .now,
              confirmation.date > entry.snapshot?.date ?? .distantPast
        else { return Timeline(entries: [entry], policy: .never) }

        var asking = entry
        asking.confirming = confirmation.row
        let expired = PortsEntry(
            date: confirmation.expires, snapshot: entry.snapshot, monitored: entry.monitored, limit: entry.limit)
        return Timeline(entries: [asking, expired], policy: .never)
    }
}

@main
struct PortsWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "PortsWidget", intent: PortsConfiguration.self, provider: Provider()) {
            PortsView(entry: $0)
        }
        .configurationDisplayName("Ports")
        .description("See listening ports and stop the processes using them.")
        .supportedFamilies([.systemMedium, .systemLarge])
    }
}
