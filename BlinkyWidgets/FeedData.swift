import Foundation

/// Where the widget server runs. oracle-vm is reached over Tailscale.
enum WidgetConfig {
    static let dataURL = URL(string: "http://oracle-vm:3100/data.json")!
}

struct FeedData: Decodable {
    let updatedAt: String?
    let audiobooks: AudiobookFeed?
    let plex: PlexFeed?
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
}

struct RecentItem: Decodable {
    let user: String
    let title: String
    let progress: Double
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
}

enum FeedLoader {
    static func load() async -> FeedData? {
        var request = URLRequest(url: WidgetConfig.dataURL)
        request.timeoutInterval = 20
        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            guard (response as? HTTPURLResponse)?.statusCode == 200 else { return nil }
            return try JSONDecoder().decode(FeedData.self, from: data)
        } catch {
            return nil
        }
    }
}
