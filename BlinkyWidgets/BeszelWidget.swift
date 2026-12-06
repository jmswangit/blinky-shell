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
            } else {
                Text("Unavailable")
                    .font(.system(size: 10, weight: .medium, design: .rounded))
                    .foregroundStyle(VPal.sub)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
    }

    private func statRows(_ stats: BeszelFeed) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            statRow("CPU", value: stats.cpu, detail: stats.cpuTemp)
            statRow("Memory", value: stats.memory)
            statRow("Disk", value: stats.disk)
            statRow("Network", value: stats.network)
            if let temps = stats.temps, !temps.isEmpty {
                Rectangle()
                    .fill(VPal.track)
                    .frame(height: 1)
                    .padding(.vertical, 2)
                ForEach(Array(temps.enumerated()), id: \.offset) { _, temp in
                    statRow(temp.name, value: temp.value)
                }
            }
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private func statRow(_ label: String, value: String?, detail: String? = nil) -> some View {
        HStack(spacing: 6) {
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
}

struct BeszelLayoutWidget: Widget {
    let kind = "BeszelLayoutWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: FeedProvider()) { entry in
            // Tap opens the Beszel system page inside Homepage.
            Group {
                if let url = BeszelPal.pageURL {
                    Link(destination: url) { SpecBeszelView(entry: entry).padding(SpecMetrics.insets) }
                } else {
                    SpecBeszelView(entry: entry).padding(SpecMetrics.insets)
                }
            }
            .containerBackground(BeszelPal.background, for: .widget)
        }
        .configurationDisplayName("Beszel")
        .description("Host stats for blinky-ubuntu.")
        .supportedFamilies([.systemLarge])
        .contentMarginsDisabled()
    }
}
