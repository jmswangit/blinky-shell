import SwiftUI
import WidgetKit

// Beszel widget: host stats for blinky-ubuntu, from the widget server's /data.json "beszel" field.
// Same frame as the ABS and Plex widgets: 24 pt sides, 30 pt top and bottom (SpecMetrics.insets),
// same header. Tap opens the Beszel system page in the app's main web view (homepage://page).

enum BeszelPal {
    static let accent = Color(hex: "4ade80")
    static let background = LinearGradient(colors: [Color(hex: "1c2a26"), Color(hex: "0c1412")],
                                           startPoint: .top, endPoint: .bottom)
    static let pageURL = specPageURL("http://blinky-ubuntu:8090/system/blinky-ubuntu")
}

struct SpecBeszelView: View {
    let entry: FeedEntry

    private var beszel: BeszelFeed? { entry.feed?.beszel }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            SpecHeader(title: "blinky-ubuntu",
                       trailing: beszel?.status ?? "",
                       color: BeszelPal.accent,
                       dimmed: entry.pulsing)
                .padding(.bottom, SpecMetrics.sectionGap)
            if let stats = beszel {
                statRows(stats)
                refreshedLine(stats)
            } else {
                Text("Unavailable")
                    .font(.system(size: 10, weight: .medium, design: .rounded))
                    .foregroundStyle(VPal.sub)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
    }

    private func statRows(_ stats: BeszelFeed) -> some View {
        VStack(alignment: .leading, spacing: 9) {
            statRow("CPU", icon: "cpu", value: stats.cpu, detail: stats.cpuTemp)
            statRow("Memory", icon: "memorychip", value: stats.memory)
            statRow("Disk", icon: "internaldrive", value: stats.disk)
            statRow("Network", icon: "arrow.up.arrow.down", value: stats.network)
            if let temps = stats.temps, !temps.isEmpty {
                Rectangle()
                    .fill(VPal.track)
                    .frame(height: 1)
                    .padding(.vertical, 3)
                ForEach(Array(temps.enumerated()), id: \.offset) { _, temp in
                    statRow(temp.name, icon: "thermometer", value: temp.value)
                }
            }
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private func statRow(_ label: String, icon: String, value: String?, detail: String? = nil) -> some View {
        HStack(spacing: 6) {
            Image(systemName: icon)
                .font(.system(size: 11, weight: .medium, design: .rounded))
                .foregroundStyle(VPal.sub)
                .frame(width: 14)
                .accessibilityHidden(true)
            Text(label)
                .font(.system(size: 11, weight: .medium, design: .rounded))
                .foregroundStyle(VPal.sub)
                .lineLimit(1)
            Spacer(minLength: 4)
            if let detail, !detail.isEmpty {
                Text(detail)
                    .font(.system(size: 11, weight: .medium, design: .rounded))
                    .foregroundStyle(VPal.sub)
                    .lineLimit(1)
            }
            Text(value ?? "–")
                .font(.system(size: 12, weight: .semibold, design: .rounded))
                .foregroundStyle(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
    }

    /// "Last refreshed 9:42 PM" in the user's local time, bottom left, 14 pt tall, below the rows.
    @ViewBuilder
    private func refreshedLine(_ stats: BeszelFeed) -> some View {
        if let time = Self.timeText(stats.fetchedAt) {
            Text("Last refreshed \(time)")
                .font(.system(size: 10, weight: .medium, design: .rounded))
                .foregroundStyle(VPal.sub)
                .lineLimit(1)
                .frame(maxWidth: .infinity, alignment: .leading)
                .frame(height: 14)
                .padding(.top, 4)
        }
    }

    static func timeText(_ iso: String?) -> String? {
        guard let iso else { return nil }
        let parser = ISO8601DateFormatter()
        parser.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        guard let date = parser.date(from: iso) else { return nil }
        let formatter = DateFormatter()
        formatter.dateStyle = .none
        formatter.timeStyle = .short
        return formatter.string(from: date)
    }
}

struct BeszelLayoutWidget: Widget {
    let kind = "BeszelLayoutWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: FeedProvider(kind: kind)) { entry in
            // Tap opens the Beszel system page inside Homepage.
            Group {
                if let url = BeszelPal.pageURL {
                    Link(destination: url) { SpecBeszelView(entry: entry).padding(SpecMetrics.insets) }
                } else {
                    SpecBeszelView(entry: entry).padding(SpecMetrics.insets)
                }
            }
            .refreshDimming()
            .containerBackground(BeszelPal.background, for: .widget)
        }
        .configurationDisplayName("Beszel")
        .description("Host stats for blinky-ubuntu.")
        .supportedFamilies([.systemLarge])
        .contentMarginsDisabled()
    }
}
