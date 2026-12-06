import SwiftUI
import WidgetKit

// Highlights widget: one random Hardcover reading-journal quote, systemLarge.
// Same frame as the ABS and Plex widgets: 24 pt sides, 30 pt top and bottom (SpecMetrics.insets),
// same header. No time or footer; the quote sits under the header and the book and author sit at the bottom.

enum HighlightsPal {
    static let accent = Color(hex: "e8c872")
    static let background = LinearGradient(colors: [Color(hex: "2b2a22"), Color(hex: "14130f")],
                                           startPoint: .top, endPoint: .bottom)
}

struct HighlightEntry: TimelineEntry {
    let date: Date
    let quote: QuoteItem?
    let count: Int
    /// True for the dimmed frame shown right after a refresh tap.
    var pulsing = false
}

struct HighlightsProvider: TimelineProvider {
    func placeholder(in context: Context) -> HighlightEntry {
        HighlightEntry(date: .now, quote: nil, count: 0)
    }

    func getSnapshot(in context: Context, completion: @escaping (HighlightEntry) -> Void) {
        completion(HighlightEntry(date: .now, quote: nil, count: 0))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<HighlightEntry>) -> Void) {
        Task {
            let loaded = await FeedLoader.load()
            let quotes = loaded.feed?.quotes ?? []
            // Each timeline build picks a new random quote, so a refresh tap shows another one.
            let pick = quotes.randomElement()
            let next = Date.now.addingTimeInterval(15 * 60)
            // Same refresh flash as the other widgets: read the tap flag without clearing it,
            // so ABS and Plex keep their own flash.
            let tapped = UserDefaults.standard.double(forKey: RefreshPulse.key)
            if tapped > 0, Date.now.timeIntervalSince1970 - tapped < 60 {
                let dim = HighlightEntry(date: .now, quote: pick, count: quotes.count, pulsing: true)
                let normal = HighlightEntry(date: .now.addingTimeInterval(2.0), quote: pick, count: quotes.count)
                completion(Timeline(entries: [dim, normal], policy: .after(next)))
            } else {
                let entry = HighlightEntry(date: loaded.fetchedAt, quote: pick, count: quotes.count)
                completion(Timeline(entries: [entry], policy: .after(next)))
            }
        }
    }
}

struct SpecHighlightsView: View {
    let entry: HighlightEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            SpecHeader(title: "Highlights",
                       trailing: entry.count > 0 ? "\(entry.count) quotes" : "",
                       color: HighlightsPal.accent,
                       dimmed: entry.pulsing)
                .padding(.bottom, SpecMetrics.sectionGap)
            if let quote = entry.quote {
                quoteBody(quote)
            } else {
                Text("No quotes yet")
                    .font(.system(size: 10, weight: .medium, design: .rounded))
                    .foregroundStyle(VPal.sub)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
    }

    private func quoteBody(_ quote: QuoteItem) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(quote.text)
                .font(.system(size: 17, weight: .medium, design: .rounded))
                .foregroundStyle(.white)
                .lineLimit(11)
                .minimumScaleFactor(0.6)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)

            VStack(alignment: .leading, spacing: 2) {
                if let title = quote.bookTitle, !title.isEmpty {
                    Text(title)
                        .font(.system(size: 12, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                }
                // Author role only (the server filters); "Unknown Author" when the book has none.
                Text((quote.author ?? "").isEmpty ? "Unknown Author" : quote.author ?? "")
                    .font(.system(size: 11, weight: .medium, design: .rounded))
                    .foregroundStyle(VPal.sub)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.top, 8)
        }
    }
}

struct HighlightsLayoutWidget: Widget {
    let kind = "HighlightsLayoutWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: HighlightsProvider()) { entry in
            SpecHighlightsView(entry: entry)
                .padding(SpecMetrics.insets)
                .containerBackground(HighlightsPal.background, for: .widget)
        }
        .configurationDisplayName("Highlights")
        .description("A random quote from your Hardcover reading journal.")
        .supportedFamilies([.systemLarge])
        .contentMarginsDisabled()
    }
}
