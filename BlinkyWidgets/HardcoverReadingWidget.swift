import SwiftUI
import WidgetKit

// Hardcover reading widget: yearly goal progress and up to three books in progress.
// Same size and margins as the Highlights widget (systemMedium, 14 pt on every side).
// Tap opens the Hardcover page through Homepage's handoff (homepage://highlight?url=...).

enum HardcoverReadPal {
    static let accent = Color(hex: "d4d4d8")
    static let background = LinearGradient(colors: [Color(hex: "2a2a2e"), Color(hex: "121214")],
                                           startPoint: .top, endPoint: .bottom)
    static let tapURL = hardcoverReadingHandoff("hardcover://https://hardcover.app")
}

/// Opens a Hardcover link through Homepage's handoff. Homepage opens only hardcover:// links.
func hardcoverReadingHandoff(_ link: String) -> URL? {
    let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "-._~"))
    guard let encoded = link.addingPercentEncoding(withAllowedCharacters: allowed) else { return nil }
    return URL(string: "homepage://highlight?url=\(encoded)")
}

/// Downloads a book cover; nil when there is no URL or the download fails.
// Short timeout: a slow cover must not stall the timeline (the widget then never gets an entry).
private func hardcoverCoverData(_ text: String?) async -> Data? {
    guard let text, let url = URL(string: text) else { return nil }
    var request = URLRequest(url: url)
    request.timeoutInterval = 5
    guard let result = try? await URLSession.shared.data(for: request) else { return nil }
    guard (result.1 as? HTTPURLResponse)?.statusCode == 200 else { return nil }
    return result.0
}

struct HardcoverReadingEntry: TimelineEntry {
    let date: Date
    let feed: HardcoverFeed?
    /// Cover bytes for each reading book, in order; nil where a cover is missing or failed to load.
    var covers: [Data?] = []
    /// True for the dimmed frame shown right after a refresh tap.
    var pulsing = false
}

struct HardcoverReadingProvider: TimelineProvider {
    func placeholder(in context: Context) -> HardcoverReadingEntry {
        HardcoverReadingEntry(date: .now, feed: nil)
    }

    func getSnapshot(in context: Context, completion: @escaping (HardcoverReadingEntry) -> Void) {
        completion(placeholder(in: context))
    }

    /// The timeline must always return. If the feed load is slow, use the saved feed, or an
    /// empty frame that says "Waiting for data". A load that never returns leaves the grey placeholder.
    static func loadWithDeadline(seconds: Double = 12) async -> LoadedFeed {
        await withCheckedContinuation { (continuation: CheckedContinuation<LoadedFeed, Never>) in
            let gate = NSLock()
            var finished = false
            let finish: (LoadedFeed) -> Void = { value in
                gate.lock()
                defer { gate.unlock() }
                guard !finished else { return }
                finished = true
                continuation.resume(returning: value)
            }
            Task { finish(await FeedLoader.load()) }
            DispatchQueue.global().asyncAfter(deadline: .now() + seconds) {
                finish(FeedLoader.cached() ?? LoadedFeed(feed: nil, images: [:], fetchedAt: .now))
            }
        }
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<HardcoverReadingEntry>) -> Void) {
        Task {
            let loaded = await Self.loadWithDeadline()
            let hardcover = loaded.feed?.hardcover
            var covers: [Data?] = []
            for book in (hardcover?.reading ?? []).prefix(1) {
                covers.append(await hardcoverCoverData(book.coverUrl))
            }
            // The server refreshes hourly; the widget checks again in an hour.
            let next = Date.now.addingTimeInterval(60 * 60)
            // Same refresh flash as the other widgets: read the tap flag without clearing it.
            let tapped = UserDefaults.standard.double(forKey: RefreshPulse.key)
            if tapped > 0, Date.now.timeIntervalSince1970 - tapped < 60 {
                let dim = HardcoverReadingEntry(date: .now, feed: hardcover, covers: covers, pulsing: true)
                let normal = HardcoverReadingEntry(date: .now.addingTimeInterval(2.0), feed: hardcover, covers: covers)
                completion(Timeline(entries: [dim, normal], policy: .after(next)))
            } else {
                let entry = HardcoverReadingEntry(date: loaded.fetchedAt, feed: hardcover, covers: covers)
                completion(Timeline(entries: [entry], policy: .after(next)))
            }
        }
    }
}

struct SpecHardcoverReadingView: View {
    let entry: HardcoverReadingEntry

    private var books: [HardcoverBook] { Array((entry.feed?.reading ?? []).prefix(1)) }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            SpecHeader(title: "Hardcover",
                       trailing: "",
                       color: HardcoverReadPal.accent,
                       dimmed: entry.pulsing)
                .padding(.bottom, SpecMetrics.sectionGap)
            VStack(alignment: .leading, spacing: 14) {
                goalBlock
                readingBlock
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
    }

    @ViewBuilder
    private var goalBlock: some View {
        if entry.feed == nil {
            Text("Waiting for data")
                .font(.system(size: 11, weight: .medium, design: .rounded))
                .foregroundStyle(VPal.sub)
                .frame(maxWidth: .infinity, alignment: .leading)
        } else if let goal = entry.feed?.goal, let target = goal.target, target > 0 {
            let progress = goal.progress ?? 0
            let fraction = min(1, max(0, Double(progress) / Double(target)))
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text(goal.year.map { String($0) + " reading goal" } ?? "Reading goal")
                        .font(.system(size: 11, weight: .medium, design: .rounded))
                        .foregroundStyle(VPal.sub)
                    Spacer(minLength: 4)
                    Text("\(progress) of \(target) books")
                        .font(.system(size: 12, weight: .semibold, design: .rounded))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                }
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule().fill(VPal.track)
                        Capsule()
                            .fill(HardcoverReadPal.accent)
                            .frame(width: geo.size.width * CGFloat(fraction))
                    }
                }
                .frame(height: 6)
            }
        } else {
            Text("No goal set")
                .font(.system(size: 11, weight: .medium, design: .rounded))
                .foregroundStyle(VPal.sub)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    @ViewBuilder
    private var readingBlock: some View {
        if books.isEmpty {
            Text("No books in progress")
                .font(.system(size: 10, weight: .medium, design: .rounded))
                .foregroundStyle(VPal.sub)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            VStack(alignment: .leading, spacing: 8) {
                ForEach(Array(books.enumerated()), id: \.offset) { index, book in
                    bookRow(book, cover: index < entry.covers.count ? entry.covers[index] : nil)
                }
                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
    }

    private func bookRow(_ book: HardcoverBook, cover: Data?) -> some View {
        let author = (book.author ?? "").isEmpty ? "Unknown Author" : (book.author ?? "")
        return HStack(alignment: .center, spacing: 10) {
            if let cover, let image = UIImage(data: cover) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
                    .frame(width: 40, height: 60)
                    .clipShape(RoundedRectangle(cornerRadius: 4))
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(book.title)
                    .font(.system(size: 13, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                    .lineLimit(2)
                Text(author)
                    .font(.system(size: 11, weight: .medium, design: .rounded))
                    .foregroundStyle(VPal.sub)
                    .lineLimit(1)
                Text("\(book.percent ?? 0)% done")
                    .font(.system(size: 11, weight: .medium, design: .rounded))
                    .foregroundStyle(VPal.sub)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

struct HardcoverReadingLayoutWidget: Widget {
    let kind = "HardcoverReadingLayoutWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: HardcoverReadingProvider()) { entry in
            // Tap opens the Hardcover page inside Homepage's handoff.
            Group {
                if let url = HardcoverReadPal.tapURL {
                    Link(destination: url) { SpecHardcoverReadingView(entry: entry).padding(14) }
                } else {
                    SpecHardcoverReadingView(entry: entry).padding(14)
                }
            }
            .refreshDimming()
            .containerBackground(HardcoverReadPal.background, for: .widget)
        }
        .configurationDisplayName("Hardcover Reading")
        .description("Your yearly reading goal and books in progress.")
        .supportedFamilies([.systemMedium])
        .contentMarginsDisabled()
    }
}

/// Second copy of the Hardcover reading widget, so two can sit on the home screen.
/// Same view, data, colours and size; a separate kind so WidgetKit treats it as its own widget.
struct HardcoverReading2LayoutWidget: Widget {
    let kind = "HardcoverReading2LayoutWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: HardcoverReadingProvider()) { entry in
            Group {
                if let url = HardcoverReadPal.tapURL {
                    Link(destination: url) { SpecHardcoverReadingView(entry: entry).padding(14) }
                } else {
                    SpecHardcoverReadingView(entry: entry).padding(14)
                }
            }
            .refreshDimming()
            .containerBackground(HardcoverReadPal.background, for: .widget)
        }
        .configurationDisplayName("Hardcover 2")
        .description("A second Hardcover reading widget.")
        .supportedFamilies([.systemMedium])
        .contentMarginsDisabled()
    }
}
