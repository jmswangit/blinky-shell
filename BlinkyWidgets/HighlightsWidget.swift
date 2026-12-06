import SwiftUI
import WidgetKit

// Highlights widget: one random Hardcover reading-journal quote, in three sizes.
// Layout follows Softcover's quote widget: quote-mark icon and refresh button in the top row
// (no title, no count), system font, book cover thumbnail with title and author.
// Large: 24 pt sides, 30 pt top and bottom (SpecMetrics.insets). Small and medium: 14 pt margins.

enum HighlightsPal {
    static let accent = Color(hex: "d4d4d8")
    static let background = LinearGradient(colors: [Color(hex: "2a2a2e"), Color(hex: "121214")],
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

    /// The next local midnight, so the quote changes once a day.
    static func nextMidnight() -> Date {
        let calendar = Calendar.current
        let startOfToday = calendar.startOfDay(for: .now)
        return calendar.date(byAdding: .day, value: 1, to: startOfToday) ?? .now.addingTimeInterval(86400)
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
            // Refreshes once a day, at the next local midnight. The refresh button still reloads on demand.
            let next = Self.nextMidnight()
            // Same refresh flash as the other widgets: read the tap flag without clearing it,
            // so ABS and Plex keep their own flash.
            let tapped = UserDefaults.standard.double(forKey: RefreshPulse.key)
            if tapped > 0, Date.now.timeIntervalSince1970 - tapped < 60 {
                let dim = HighlightEntry(date: .now, quote: pick, count: quotes.count, coverData: cover, pulsing: true)
                let normal = HighlightEntry(date: .now.addingTimeInterval(4.0), quote: pick, count: quotes.count, coverData: cover)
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
        Group {
            if let quote = entry.quote {
                switch family {
                case .systemSmall: smallBody(quote)
                case .systemMedium: mediumBody(quote)
                default: largeBody(quote)
                }
            } else {
                VStack(spacing: 0) {
                    topRow(icon: 18)
                    Text("No quotes yet")
                        .font(.system(.caption))
                        .foregroundStyle(.white.opacity(0.7))
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
        }
        .padding(isLarge ? SpecMetrics.insets : EdgeInsets(top: 14, leading: 14, bottom: 14, trailing: 14))
    }

    /// Softcover's top row: quote-mark icon left, refresh button right. No title, no count.
    private func topRow(icon: CGFloat) -> some View {
        HStack {
            Image(systemName: "quote.opening")
                .font(.system(size: icon))
                .foregroundStyle(.white.opacity(0.8))
                .accessibilityHidden(true)
            Spacer()
            SpecRefresh(dimmed: entry.pulsing)
        }
        .frame(height: 22)
    }

    private func largeBody(_ quote: QuoteItem) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            topRow(icon: 28)
            Text(quote.text)
                .font(.system(.title3))
                .foregroundStyle(.white)
                .lineLimit(6)
                .minimumScaleFactor(0.65)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            HStack(alignment: .center, spacing: 10) {
                cover(width: 44, height: 66)
                attribution(quote, titleStyle: .subheadline, authorStyle: .subheadline, lineLimit: 2, fitTitlePoints: 15)
            }
        }
    }

    private func mediumBody(_ quote: QuoteItem) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            topRow(icon: 20)
            HStack(alignment: .top, spacing: 12) {
                cover(width: 56, height: 84)
                VStack(alignment: .leading, spacing: 6) {
                    Text(quote.text)
                        .font(.system(.callout))
                        .foregroundStyle(.white)
                        .lineLimit(6)
                        .minimumScaleFactor(0.6)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                    attribution(quote, titleStyle: .caption, authorStyle: .caption2, lineLimit: 1, fitTitlePoints: 12)
                }
            }
        }
    }

    private func smallBody(_ quote: QuoteItem) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            topRow(icon: 16)
            Text(quote.text)
                .font(.system(.caption))
                .foregroundStyle(.white)
                .lineLimit(6)
                .minimumScaleFactor(0.5)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            attribution(quote, titleStyle: .caption2, authorStyle: .caption2, lineLimit: 1)
        }
    }

    /// Book cover from the feed, or nothing when there is no cover (or the download failed).
    @ViewBuilder
    private func cover(width: CGFloat, height: CGFloat) -> some View {
        if let data = entry.coverData, let image = UIImage(data: data) {
            Image(uiImage: image)
                .resizable()
                .scaledToFill()
                .frame(width: width, height: height)
                .clipShape(RoundedRectangle(cornerRadius: 4))
        }
    }

    /// Bold book title and author line. The author is the Author role only;
    /// the server sends "Unknown Author" when a book has none.
    /// `fitTitlePoints` (medium and large): the title starts at that size, wraps to up to 2 lines and
    /// shrinks to fit, down to a 10 pt floor. Without it the title uses `titleStyle` as before.
    private func attribution(_ quote: QuoteItem, titleStyle: Font.TextStyle, authorStyle: Font.TextStyle, lineLimit: Int, fitTitlePoints: CGFloat? = nil) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            if let title = quote.bookTitle, !title.isEmpty {
                if let points = fitTitlePoints {
                    Text(title)
                        .font(.system(size: points, weight: .bold))
                        .foregroundStyle(.white.opacity(0.9))
                        .lineLimit(2)
                        .minimumScaleFactor(10 / points)
                } else {
                    Text(title)
                        .font(.system(titleStyle, weight: .bold))
                        .foregroundStyle(.white.opacity(0.9))
                        .lineLimit(lineLimit)
                }
            }
            Text((quote.author ?? "").isEmpty ? "Unknown Author" : quote.author ?? "")
                .font(.system(authorStyle))
                .foregroundStyle(.white.opacity(0.7))
                .lineLimit(lineLimit)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Tap target for the whole widget. It opens Homepage with the Hardcover link in its `url`
/// parameter (homepage://highlight?url=...), and the app opens that link in Hardcover.
/// Nil, so no tap target, when the quote has no book slug.
func highlightsTapURL(_ entry: HighlightEntry) -> URL? {
    guard let slug = entry.quote?.bookSlug, !slug.isEmpty else { return nil }
    let hardcover = "hardcover://https://hardcover.app/books/\(slug)/journals/@Swan?events%5B%5D=quote&events%5B%5D=note"
    // Encode everything except unreserved characters, so the inner link travels as one value.
    let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "-._~"))
    guard let encoded = hardcover.addingPercentEncoding(withAllowedCharacters: allowed) else { return nil }
    return URL(string: "homepage://highlight?url=\(encoded)")
}

struct HighlightsLayoutWidget: Widget {
    let kind = "HighlightsLayoutWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: HighlightsProvider()) { entry in
            // The whole widget is one Link (tap opens the book's notes and quotes in Hardcover).
            // The refresh button inside it stays its own control. No link without a book slug.
            Group {
                if let url = highlightsTapURL(entry) {
                    Link(destination: url) {
                        SpecHighlightsView(entry: entry)
                    }
                } else {
                    SpecHighlightsView(entry: entry)
                }
            }
            .refreshDimming()
            .containerBackground(HighlightsPal.background, for: .widget)
        }
        .configurationDisplayName("Highlights")
        .description("A random quote from your Hardcover reading journal.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
        .contentMarginsDisabled()
    }
}
