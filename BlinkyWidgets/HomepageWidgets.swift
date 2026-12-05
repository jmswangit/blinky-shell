import WidgetKit
import SwiftUI

@main
struct HomepageWidgets: WidgetBundle {
    var body: some Widget {
        AudiobookshelfWidget()
        PlexWidget()
        ABSHeroWidget()
        ABSGridWidget()
        ABSDenseWidget()
        ABSSplitWidget()
        PlexPosterHeroWidget()
        PlexDenseWidget()
        PlexGridWidget()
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
