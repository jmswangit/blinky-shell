import WidgetKit
import SwiftUI

@main
struct HomepageWidgets: WidgetBundle {
    var body: some Widget {
        AudiobookshelfWidget()
        PlexWidget()
        ABSHeroWidget()
        ABSGridWidget()
        ABSMinimalWidget()
        ABSSplitWidget()
        PlexPosterHeroWidget()
        PlexDenseWidget()
        PlexGridWidget()
        PlexTextWidget()
    }
}

struct FeedEntry: TimelineEntry {
    let date: Date
    let feed: FeedData?
    let images: [String: Data]
}

struct FeedProvider: TimelineProvider {
    func placeholder(in context: Context) -> FeedEntry {
        FeedEntry(date: .now, feed: nil, images: [:])
    }

    func getSnapshot(in context: Context, completion: @escaping (FeedEntry) -> Void) {
        completion(FeedEntry(date: .now, feed: nil, images: [:]))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<FeedEntry>) -> Void) {
        Task {
            let loaded = await FeedLoader.load()
            let entry = FeedEntry(date: .now, feed: loaded.feed, images: loaded.images)
            let next = Date.now.addingTimeInterval(15 * 60)
            completion(Timeline(entries: [entry], policy: .after(next)))
        }
    }
}

struct AudiobookshelfWidget: Widget {
    let kind = "AudiobookshelfWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: FeedProvider()) { entry in
            AudiobookshelfView(entry: entry)
                .containerBackground(Color(hex: "1a1a2e"), for: .widget)
        }
        .configurationDisplayName("Audiobookshelf")
        .description("What's being read and recent listening sessions.")
        .supportedFamilies([.systemLarge])
    }
}

struct PlexWidget: Widget {
    let kind = "PlexWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: FeedProvider()) { entry in
            PlexView(entry: entry)
                .containerBackground(Color(hex: "1a1a1a"), for: .widget)
        }
        .configurationDisplayName("Plex")
        .description("Now playing and recently watched.")
        .supportedFamilies([.systemLarge])
    }
}
