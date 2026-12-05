import SwiftUI
import UIKit
import WidgetKit
import XCTest

// Renders every widget layout at systemLarge size with synthetic data (no real
// names, titles or artwork) and writes PNGs to $PREVIEW_DIR for CI artifacts.
@MainActor
final class WidgetPreviewTests: XCTestCase {
    private static let widgetSize = CGSize(width: 364, height: 382)
    private static let referenceMs = 1_790_000_000_000.0

    private var outputDir: URL {
        let base = ProcessInfo.processInfo.environment["PREVIEW_DIR"].map { URL(fileURLWithPath: $0) }
            ?? FileManager.default.temporaryDirectory.appendingPathComponent("widget-previews")
        try? FileManager.default.createDirectory(at: base, withIntermediateDirectories: true)
        return base
    }

    func testRenderAllWidgetLayouts() throws {
        let feed = try makeFeed()
        var images: [String: Data] = [:]
        for i in 0..<12 {
            images["/cover/sample-\(i)"] = syntheticArt(hue: CGFloat(i) / 12, size: CGSize(width: 240, height: 240))
        }
        for key in ["/poster/sample-show", "/poster/sample-movie"] {
            images[key] = syntheticArt(hue: key.count % 2 == 0 ? 0.08 : 0.58, size: CGSize(width: 240, height: 360))
        }
        let entry = FeedEntry(date: Date(timeIntervalSince1970: Self.referenceMs / 1000), feed: feed, images: images)

        let absBG = VPal.absBG
        let plexBG = VPal.plexBG

        try render("audiobookshelf", AudiobookshelfView(entry: entry), background: Color(hex: "1a1a2e"))
        try render("plex", PlexView(entry: entry), background: Color(hex: "1a1a1a"))
        try render("abs-hero", ABSHeroView(entry: entry).padding(WidgetInsets.content), background: absBG)
        try render("abs-dense", ABSDenseView(entry: entry).padding(WidgetInsets.content), background: absBG)
        try render("plex-dense", PlexDenseView(entry: entry).padding(WidgetInsets.content), background: plexBG)
        // Accented rendering (home screen tint).
        try render("abs-dense-accented",
                   ABSDenseView(entry: entry).padding(WidgetInsets.content)
                       .environment(\.widgetRenderingMode, .accented),
                   background: absBG)
        try render("plex-dense-accented",
                   PlexDenseView(entry: entry).padding(WidgetInsets.content)
                       .environment(\.widgetRenderingMode, .accented),
                   background: plexBG)

        // Approved spec layouts. ABS: 1, 3, 6, 0 active. Plex: 1, 4, 6, 0 playing. Each with 5 recents.
        for active in [1, 2, 3, 4, 6, 0] {
            let absEntry = FeedEntry(date: Date(), feed: try makeSpecFeed(reading: active, playing: 0), images: images)
            try render("abs-spec-\(active)", SpecABSView(entry: absEntry).padding(SpecMetrics.insets), background: absBG)
        }
        for playing in [1, 4, 6, 0] {
            let plexEntry = FeedEntry(date: Date(), feed: try makeSpecFeed(reading: 0, playing: playing), images: images)
            try render("plex-spec-\(playing)", SpecPlexView(entry: plexEntry).padding(SpecMetrics.insets), background: plexBG)
        }
        let accentedAbs = FeedEntry(date: Date(), feed: try makeSpecFeed(reading: 3, playing: 0), images: images)
        try render("abs-spec-3-accented",
                   SpecABSView(entry: accentedAbs).padding(SpecMetrics.insets)
                       .environment(\.widgetRenderingMode, .accented),
                   background: absBG)
        let accentedPlex = FeedEntry(date: Date(), feed: try makeSpecFeed(reading: 0, playing: 4), images: images)
        try render("plex-spec-4-accented",
                   SpecPlexView(entry: accentedPlex).padding(SpecMetrics.insets)
                       .environment(\.widgetRenderingMode, .accented),
                   background: plexBG)
    }

    private func render<V: View, S: ShapeStyle>(_ name: String, _ view: V, background: S) throws {
        let framed = view
            .frame(width: Self.widgetSize.width, height: Self.widgetSize.height)
            .background(background)
        let renderer = ImageRenderer(content: framed)
        renderer.scale = 3
        guard let image = renderer.uiImage, let png = image.pngData() else {
            XCTFail("Could not render \(name)")
            return
        }
        try png.write(to: outputDir.appendingPathComponent("\(name).png"))
    }

    private func syntheticArt(hue: CGFloat, size: CGSize) -> Data {
        let image = UIGraphicsImageRenderer(size: size).image { ctx in
            UIColor(hue: hue, saturation: 0.55, brightness: 0.75, alpha: 1).setFill()
            ctx.fill(CGRect(origin: .zero, size: size))
            UIColor.white.withAlphaComponent(0.25).setFill()
            ctx.fill(CGRect(x: size.width * 0.12, y: size.height * 0.2, width: size.width * 0.76, height: size.height * 0.08))
        }
        return image.pngData() ?? Data()
    }

    /// Spec fixtures: fake names only. Times are relative to now so the ages read minutes.
    /// `reading` active listeners, `playing` active watchers, always 5 recents.
    private func makeSpecFeed(reading: Int, playing: Int) throws -> FeedData {
        let nowMs = Date().timeIntervalSince1970 * 1000
        let nowSec = nowMs / 1000
        let users = ["Alice", "Bob", "Carol", "Dan"]
        let titles = ["The Sample Harbor", "Quiet Circuits", "Paper Lanterns", "Northern Atlas",
                      "Glass Orchard", "Tidewater Notes", "Velvet Engines", "Little Meridian"]

        let readingJSON: [[String: Any]] = (0..<reading).map { i in
            ["user": users[i % users.count], "title": titles[i % titles.count], "author": "Sample Author",
             "progress": 0.15 + Double(i) * 0.12, "remainingSeconds": 3600.0 + Double(i) * 900,
             "lastUpdate": nowMs - Double(i + 1) * 240_000, "coverPath": "/cover/sample-\(i % 12)"]
        }
        let recentJSON: [[String: Any]] = (0..<7).map { i in
            ["user": users[(i + 1) % users.count], "title": titles[(i + 3) % titles.count],
             "progress": Double((i * 23) % 100) / 100, "updatedAt": nowMs - Double(i + 2) * 1_500_000,
             "coverPath": "/cover/sample-\((i + 4) % 12)", "listened": 1200.0]
        }
        let playingJSON: [[String: Any]] = (0..<playing).map { i in
            ["title": i % 2 == 0 ? "Sample Show" : "Night Ferry",
             "subtitle": i % 2 == 0 ? "Sample Show - S01E0\(i + 1)" : "2026 · 1h 42m",
             "user": users[i % users.count], "progress": "\(30 + i * 9)%",
             "posterPath": i % 2 == 0 ? "/poster/sample-show" : "/poster/sample-movie"]
        }
        // Five distinct items so the spec's five recent rows show (watchedAt is epoch seconds).
        let plexRecentJSON: [[String: Any]] = [
            ["title": "Sample Show", "subtitle": "Sample Show - S01E03", "user": "Alice", "progress": "100%",
             "posterPath": "/poster/sample-show", "watchedAt": nowSec - 300],
            ["title": "Night Ferry", "subtitle": "2023 · 1h 58m", "user": "Bob", "progress": "100%",
             "posterPath": "/poster/sample-movie", "watchedAt": nowSec - 3600],
            ["title": "Glass Orchard", "subtitle": "2024 · 1h 58m", "user": "Carol", "progress": "100%",
             "posterPath": "/poster/sample-movie", "watchedAt": nowSec - 7200],
            ["title": "Quiet Circuits", "subtitle": "2023 · 2h 6m", "user": "Dan", "progress": "62%",
             "posterPath": "/poster/sample-movie", "watchedAt": nowSec - 14400],
            ["title": "Little Meridian", "subtitle": "2022 · 1h 37m", "user": "Bob", "progress": "100%",
             "posterPath": "/poster/sample-show", "watchedAt": nowSec - 20000],
            ["title": "Copper Season", "subtitle": "2025 · 1h 49m", "user": "Carol", "progress": "100%",
             "posterPath": "/poster/sample-movie", "watchedAt": nowSec - 26000],
            ["title": "Hollow Summit", "subtitle": "2021 · 2h 2m", "user": "Dan", "progress": "100%",
             "posterPath": "/poster/sample-show", "watchedAt": nowSec - 32000],
            ["title": "Velvet Engines", "subtitle": "2024 · 1h 44m", "user": "Alice", "progress": "100%",
             "posterPath": "/poster/sample-movie", "watchedAt": nowSec - 38000],
        ]

        let json: [String: Any] = [
            "updatedAt": "2026-12-05T12:00:00Z",
            "audiobooks": ["reading": readingJSON, "recent": recentJSON],
            "plex": ["nowPlaying": playingJSON, "recent": plexRecentJSON]
        ]
        let data = try JSONSerialization.data(withJSONObject: json)
        return try JSONDecoder().decode(FeedData.self, from: data)
    }

    private func makeFeed() throws -> FeedData {
        let now = Self.referenceMs
        let users = ["Alice", "Bob", "Carol"]
        let books = ["The Sample Harbor", "Quiet Circuits", "Paper Lanterns", "Northern Atlas",
                     "Glass Orchard", "Tidewater Notes", "Velvet Engines", "Little Meridian",
                     "Copper Season", "Hollow Summit", "Field Guide", "Lantern Ridge"]

        let reading: [[String: Any]] = books.prefix(3).enumerated().map { i, title in
            ["user": users[i], "title": title, "author": "Sample Author \(i + 1)",
             "progress": 0.2 + Double(i) * 0.25, "remainingSeconds": 5400.0 + Double(i) * 1800,
             "lastUpdate": now - Double(i) * 3_600_000, "coverPath": "/cover/sample-\(i)"]
        }

        let recent: [[String: Any]] = books.enumerated().map { i, title in
            ["user": users[i % users.count], "title": title, "progress": Double((i * 13) % 100) / 100,
             "updatedAt": now - Double(i) * 1_800_000, "coverPath": "/cover/sample-\(i)",
             "listened": Double(900 + i * 300)]
        }

        let nowPlaying: [[String: Any]] = [
            ["title": "Sample Movie", "subtitle": "2026 · 1h 42m", "user": "Bob",
             "progress": "38%", "posterPath": "/poster/sample-movie"]
        ]

        // Same show, same user, within two hours: should merge into one entry.
        // A different show an hour later stays separate.
        let plexRecent: [[String: Any]] = [
            ["title": "Sample Show", "subtitle": "Sample Show - S01E03", "user": "Alice",
             "progress": "100%", "posterPath": "/poster/sample-show", "watchedAt": now],
            ["title": "Sample Show", "subtitle": "Sample Show - S01E02", "user": "Alice",
             "progress": "100%", "posterPath": "/poster/sample-show", "watchedAt": now - 900_000],
            ["title": "Sample Show", "subtitle": "Sample Show - S01E01", "user": "Alice",
             "progress": "100%", "posterPath": "/poster/sample-show", "watchedAt": now - 1_800_000],
            ["title": "Night Ferry", "subtitle": "Night Ferry - S02E05", "user": "Bob",
             "progress": "100%", "posterPath": "/poster/sample-movie", "watchedAt": now - 3_600_000],
            ["title": "Glass Orchard", "subtitle": "2024 · 1h 58m", "user": "Carol",
             "progress": "100%", "posterPath": "/poster/sample-movie", "watchedAt": now - 7_200_000],
            ["title": "Quiet Circuits", "subtitle": "2023 · 2h 6m", "user": "Carol",
             "progress": "62%", "posterPath": "/poster/sample-movie", "watchedAt": now - 14_400_000]
        ]

        let json: [String: Any] = [
            "updatedAt": "2026-12-05T12:00:00Z",
            "audiobooks": ["reading": reading, "recent": recent],
            "plex": ["nowPlaying": nowPlaying, "recent": plexRecent]
        ]
        let data = try JSONSerialization.data(withJSONObject: json)
        return try JSONDecoder().decode(FeedData.self, from: data)
    }
}
