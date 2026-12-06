import WidgetKit
import SwiftUI
import Foundation

/// The widget server runs on oracle-vm and is reached over Tailscale.
enum WidgetConfig {
    static let serverBase = URL(string: "http://oracle-vm:3100")!
    static let dataURL = serverBase.appendingPathComponent("data.json")

    static func url(for path: String) -> URL? {
        URL(string: path, relativeTo: serverBase)?.absoluteURL
    }
}

struct FeedData: Decodable {
    let updatedAt: String?
    let audiobooks: AudiobookFeed?
    let plex: PlexFeed?
    /// Hardcover reading-journal quotes, newest first. Absent in feeds from older servers.
    let quotes: [QuoteItem]?
    /// Beszel host stats for blinky-ubuntu; nil when the server has no fresh reading.
    let beszel: BeszelFeed?
    /// Hardcover reading goal and books in progress; nil until the server's first good load.
    let hardcover: HardcoverFeed?
}

/// Hardcover yearly goal and books in progress, from the widget server (refreshed hourly).
struct HardcoverFeed: Decodable {
    let goal: HardcoverGoal?
    let reading: [HardcoverBook]?
    let fetchedAt: String?
}

struct HardcoverGoal: Decodable {
    let target: Int?
    let progress: Int?
    let year: Int?
}

struct HardcoverBook: Decodable {
    let title: String
    let author: String?
    let coverUrl: String?
    /// Percent done, 0–100.
    let percent: Int?
}

/// Beszel host stats, as the widget server passes them through (values are display strings).
struct BeszelFeed: Decodable {
    let status: String?
    let cpu: String?
    let cpuTemp: String?
    let memory: String?
    let disk: String?
    let network: String?
    let temps: [BeszelTemp]?
    /// ISO 8601 time of the reading the widget server holds.
    let fetchedAt: String?

    enum CodingKeys: String, CodingKey {
        case status, cpu, memory, disk, network, temps, fetchedAt
        case cpuTemp = "cpu_temp"
    }
}

struct BeszelTemp: Decodable {
    let name: String
    let value: String
}

/// One Hardcover quote for the Highlights widget.
struct QuoteItem: Decodable {
    let text: String
    let bookTitle: String?
    let author: String?
    let quoteId: Int?
    let bookId: Int?
    /// Book cover image URL from Hardcover; nil when the book has no cover.
    let coverUrl: String?
    /// Hardcover book slug for the tap-through link; nil when the server sent none.
    let bookSlug: String?
}

struct AudiobookFeed: Decodable {
    let reading: [ReadingItem]?
    let recent: [RecentItem]?
    let error: String?
}

struct ReadingItem: Decodable {
    let user: String
    let title: String
    let author: String?
    let progress: Double
    let remainingSeconds: Double?
    let lastUpdate: Double?
    let coverPath: String?
}

struct RecentItem: Decodable {
    let user: String
    let title: String
    let progress: Double
    let updatedAt: Double?
    let coverPath: String?
    let listened: Double?
}

struct PlexFeed: Decodable {
    let nowPlaying: [PlexItem]?
    let recent: [PlexItem]?
    let error: String?
}

struct PlexItem: Decodable {
    let title: String
    let subtitle: String?
    let user: String?
    let progress: String?
    let posterPath: String?
    let watchedAt: Double?
    /// Release year (movies only, when the feed has one).
    let year: Int?
}

struct LoadedFeed {
    let feed: FeedData?
    let images: [String: Data]
    /// When this feed was fetched. For cached data this is the time of the last good fetch.
    let fetchedAt: Date
}

enum FeedLoader {
    private static let cacheKey = "lastGoodFeed"
    private static let cacheTimeKey = "lastGoodFeedAt"

    /// The last good feed saved on this device, or nil when none has loaded yet.
    static func cached() -> LoadedFeed? {
        guard
            let raw = UserDefaults.standard.data(forKey: cacheKey),
            let feed = try? JSONDecoder().decode(FeedData.self, from: raw)
        else { return nil }
        return LoadedFeed(
            feed: feed,
            images: [:],
            fetchedAt: Date(timeIntervalSince1970: UserDefaults.standard.double(forKey: cacheTimeKey))
        )
    }

    static func load() async -> LoadedFeed {
        let feed: FeedData
        let fetchedAt: Date
        if let fresh = await fetchFeed() {
            feed = fresh.feed
            fetchedAt = .now
            UserDefaults.standard.set(fresh.raw, forKey: cacheKey)
            UserDefaults.standard.set(Date.now.timeIntervalSince1970, forKey: cacheTimeKey)
        } else if let raw = UserDefaults.standard.data(forKey: cacheKey),
                  let cached = try? JSONDecoder().decode(FeedData.self, from: raw) {
            // Server unreachable: keep showing the last good feed, dated to when it was fetched.
            feed = cached
            fetchedAt = Date(timeIntervalSince1970: UserDefaults.standard.double(forKey: cacheTimeKey))
        } else {
            return LoadedFeed(feed: nil, images: [:], fetchedAt: .now)
        }

        var paths = Set<String>()
        for item in feed.audiobooks?.reading ?? [] {
            if let path = item.coverPath { paths.insert(path) }
        }
        for item in feed.audiobooks?.recent ?? [] {
            if let path = item.coverPath { paths.insert(path) }
        }
        for item in feed.plex?.nowPlaying ?? [] {
            if let path = item.posterPath { paths.insert(path) }
        }
        for item in feed.plex?.recent ?? [] {
            if let path = item.posterPath { paths.insert(path) }
        }

        var images: [String: Data] = [:]
        await withTaskGroup(of: (String, Data?).self) { group in
            for path in paths {
                group.addTask { (path, await fetchBytes(path)) }
            }
            for await (path, data) in group {
                if let data { images[path] = data }
            }
        }
        return LoadedFeed(feed: feed, images: images, fetchedAt: fetchedAt)
    }

    private static func fetchFeed() async -> (feed: FeedData, raw: Data)? {
        var request = URLRequest(url: WidgetConfig.dataURL)
        request.timeoutInterval = 20
        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            guard (response as? HTTPURLResponse)?.statusCode == 200 else { return nil }
            return (try JSONDecoder().decode(FeedData.self, from: data), data)
        } catch {
            return nil
        }
    }

    private static func fetchBytes(_ path: String) async -> Data? {
        guard let url = WidgetConfig.url(for: path) else { return nil }
        var request = URLRequest(url: url)
        request.timeoutInterval = 20
        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            guard (response as? HTTPURLResponse)?.statusCode == 200 else { return nil }
            return data
        } catch {
            return nil
        }
    }
}

/// Formatting copied from the server renderer so the text matches.
enum Format {
    static func duration(_ seconds: Double) -> String {
        if seconds <= 0 { return "0m" }
        let hours = Int(seconds / 3600)
        let minutes = Int(((seconds.truncatingRemainder(dividingBy: 3600)) / 60).rounded())
        return hours > 0 ? "\(hours)h \(minutes)m" : "\(minutes)m"
    }

    static func timeAgo(_ milliseconds: Double?) -> String {
        guard let milliseconds, milliseconds > 0 else { return "" }
        let diff = Date().timeIntervalSince1970 * 1000 - milliseconds
        let mins = Int(diff / 60_000)
        let hrs = Int(diff / 3_600_000)
        let days = Int(diff / 86_400_000)
        if mins < 1 { return "just now" }
        if mins < 60 { return "\(mins)m ago" }
        if hrs < 24 { return "\(hrs)h ago" }
        return "\(days)d ago"
    }

    static func updated(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US")
        formatter.dateFormat = "h:mm a"
        return "Updated: \(formatter.string(from: date))"
    }
}

struct FeedEntry: TimelineEntry {
    let date: Date
    let feed: FeedData?
    let images: [String: Data]
    /// True for the dimmed frame shown right after a refresh tap.
    var pulsing = false
}

struct FeedProvider: TimelineProvider {
    let kind: String

    func placeholder(in context: Context) -> FeedEntry {
        FeedEntry(date: .now, feed: nil, images: [:])
    }

    func getSnapshot(in context: Context, completion: @escaping (FeedEntry) -> Void) {
        completion(FeedEntry(date: .now, feed: nil, images: [:]))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<FeedEntry>) -> Void) {
        Task {
            let loaded = await FeedLoader.load()
            let next = Date.now.addingTimeInterval(15 * 60)
            // A refresh tap sets the flag (see RefreshWidgetsIntent). Show a dimmed
            // frame, then the normal one. Each widget kind flashes once per tap.
            if RefreshPulse.shouldFlash(kind: kind) {
                let dim = FeedEntry(date: .now, feed: loaded.feed, images: loaded.images, pulsing: true)
                let normal = FeedEntry(date: .now.addingTimeInterval(4.0), feed: loaded.feed, images: loaded.images)
                completion(Timeline(entries: [dim, normal], policy: .after(next)))
            } else {
                let entry = FeedEntry(date: loaded.fetchedAt, feed: loaded.feed, images: loaded.images)
                completion(Timeline(entries: [entry], policy: .after(next)))
            }
        }
    }
}


enum RefreshPulse {
    static let key = "refreshPulseAt"

    /// True once per refresh tap for each widget kind. Timeline builds after the first one
    /// for the same tap return the normal frame, so the flash cannot repeat.
    static func shouldFlash(kind: String) -> Bool {
        let tapped = UserDefaults.standard.double(forKey: key)
        guard tapped > 0, Date.now.timeIntervalSince1970 - tapped < 60 else { return false }
        let seenKey = "refreshPulseSeen.\(kind)"
        guard UserDefaults.standard.double(forKey: seenKey) != tapped else { return false }
        UserDefaults.standard.set(tapped, forKey: seenKey)
        return true
    }
}
