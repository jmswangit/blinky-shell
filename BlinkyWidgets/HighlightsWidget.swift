import SwiftUI
import WidgetKit

// Highlights widget: one random Hardcover reading-journal quote, in three sizes.
// Large: 24 pt sides, 30 pt top and bottom (SpecMetrics.insets), same header as ABS and Plex,
// quote under the header, book and author at the bottom. No time or footer.
// Small and medium: 14 pt margins on all sides. Medium shows the book cover when the feed has one.

enum HighlightsPal {
    static let accent = Color(hex: "e8c872")
    static let background = LinearGradient(colors: [Color(hex: "2b2a22"), Color(hex: "14130f")],
                                           startPoint: .top, endPoint: .bottom)
}

struct HighlightEntry: TimelineEntry {
    let date: Date
    let quote: QuoteItem?
    let count: Int
    /// Cover bytes for the picked quote's book; nil when the feed has no cover or it failed to load.
    var coverData: Data? = nil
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

    /// Downloads the book cover at the URL from the feed; nil when there is no URL or the download fails.
    static func coverData(for quote: QuoteItem?) async -> Data? {
        guard let text = quote?.coverUrl, let url = URL(string: text) else { return nil }
        guard let result = try? await URLSession.shared.data(from: url) else { return nil }
        return result.0
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<HighlightEntry>) -> Void) {
        Task {
            let loaded = await FeedLoader.load()
            let quotes = loaded.feed?.quotes ?? []
            // Each timeline build picks a new random quote, so a refresh tap shows another one.
            let pick = quotes.randomElement()
            let cover = await Self.coverData(for: pick)
            let next = Date.now.addingTimeInterval(15 * 60)
            // Same refresh flash as the other widgets: read the tap flag without clearing it,
            // so ABS and Plex keep their own flash.
            let tapped = UserDefaults.standard.double(forKey: RefreshPulse.key)
            if tapped > 0, Date.now.timeIntervalSince1970 - tapped < 60 {
                let dim = HighlightEntry(date: .now, quote: pick, count: quotes.count, coverData: cover, pulsing: true)
                let normal = HighlightEntry(date: .now.addingTimeInterval(2.0), quote: pick, count: quotes.count, coverData: cover)
                completion(Timeline(entries: [dim, normal], policy: .after(next)))
            } else {
                let entry = HighlightEntry(date: loaded.fetchedAt, quote: pick, count: quotes.count, coverData: cover)
                completion(Timeline(entries: [entry], policy: .after(next)))
            }
        }
    }
}

struct SpecHighlightsView: View {
    let entry: HighlightEntry
    @Environment(\.widgetFamily) private var family

    private var isLarge: Bool { family == .systemLarge }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            SpecHeader(title: "Highlights",
                       trailing: isLarge && entry.count > 0 ? "\(entry.count) quotes" : "",
                       color: HighlightsPal.accent,
                       dimmed: entry.pulsing)
                .padding(.bottom, isLarge ? SpecMetrics.sectionGap : 6)
            content
        }
        .padding(isLarge ? SpecMetrics.insets : EdgeInsets(top: 14, leading: 14, bottom: 14, trailing: 14))
    }

    @ViewBuilder
    private var content: some View {
        if let quote = entry.quote {
            switch family {
            case .systemSmall: smallBody(quote)
            case .systemMedium: mediumBody(quote)
            default: largeBody(quote)
            }
        } else {
            Text("No quotes yet")
                .font(.system(size: 10, weight: .medium, design: .rounded))
                .foregroundStyle(VPal.sub)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private func largeBody(_ quote: QuoteItem) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(quote.text)
                .font(.system(size: 17, weight: .medium, design: .rounded))
                .foregroundStyle(.white)
                .lineLimit(11)
                .minimumScaleFactor(0.6)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            attribution(quote, titleSize: 12, authorSize: 11, titleLines: 1)
                .padding(.top, 8)
        }
    }

    private func mediumBody(_ quote: QuoteItem) -> some View {
        HStack(alignment: .top, spacing: 12) {
            if let data = entry.coverData, let image = UIImage(data: data) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
                    .frame(width: 56, height: 84)
                    .clipShape(RoundedRectangle(cornerRadius: 4))
            }
            VStack(alignment: .leading, spacing: 0) {
                Text(quote.text)
                    .font(.system(size: 13, weight: .medium, design: .rounded))
                    .foregroundStyle(.white)
                    .lineLimit(4)
                    .minimumScaleFactor(0.6)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                attribution(quote, titleSize: 11, authorSize: 10, titleLines: 1)
                    .padding(.top, 6)
            }
        }
    }

    private func smallBody(_ quote: QuoteItem) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(quote.text)
                .font(.system(size: 12, weight: .medium, design: .rounded))
                .foregroundStyle(.white)
                .lineLimit(7)
                .minimumScaleFactor(0.6)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            attribution(quote, titleSize: 10, authorSize: 9, titleLines: 1)
                .padding(.top, 4)
        }
    }

    /// Book title, then the Author-role author line ("Unknown Author" when the server sent none).
    private func attribution(_ quote: QuoteItem, titleSize: CGFloat, authorSize: CGFloat, titleLines: Int) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            if let title = quote.bookTitle, !title.isEmpty {
                Text(title)
                    .font(.system(size: titleSize, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                    .lineLimit(titleLines)
            }
            Text((quote.author ?? "").isEmpty ? "Unknown Author" : quote.author ?? "")
                .font(.system(size: authorSize, weight: .medium, design: .rounded))
                .foregroundStyle(VPal.sub)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct HighlightsLayoutWidget: Widget {
    let kind = "HighlightsLayoutWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: HighlightsProvider()) { entry in
            SpecHighlightsView(entry: entry)
                .containerBackground(HighlightsPal.background, for: .widget)
        }
        .configurationDisplayName("Highlights")
        .description("A random quote from your Hardcover reading journal.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
        .contentMarginsDisabled()
    }
}
