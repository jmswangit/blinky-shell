import SwiftUI
import WidgetKit

// Shared helpers for the ABS and Plex spec layouts (SpecLayouts.swift): palette, names,
// artwork, and Plex recent grouping. The legacy widget variants were removed.

enum VPal {
    static let abs = Color(hex: "8f9bff")
    static let plex = Color(hex: "e5a00d")
    static let plexRecent = Color(hex: "cc7b19")
    static let track = Color.white.opacity(0.14)
    static let sub = Color.white.opacity(0.65)
    static let faint = Color.white.opacity(0.42)
    static let absBG = LinearGradient(colors: [Color(hex: "262850"), Color(hex: "141427")],
                                      startPoint: .top, endPoint: .bottom)
    static let plexBG = LinearGradient(colors: [Color(hex: "2a2a2e"), Color(hex: "121214")],
                                       startPoint: .top, endPoint: .bottom)
}

func vName(_ name: String) -> String {
    name.components(separatedBy: "@").first ?? name
}

/// Fixed-size artwork for Plex posters (portrait).
struct VArt: View {
    let image: UIImage?
    let width: CGFloat
    let height: CGFloat
    var radius: CGFloat = 8

    var body: some View {
        Group {
            if let image {
                Image(uiImage: image).resizable().scaledToFill()
            } else {
                Rectangle().fill(Color.white.opacity(0.08))
            }
        }
        .frame(width: width, height: height)
        .clipped()
        .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
    }
}

// MARK: - Plex variants

/// One line in the recent list. Several episodes of the same show become one entry.
struct PlexGroup: Identifiable {
    let id: String
    let title: String
    let detail: String
    let poster: String?
    /// detail without the age (used by the spec layout, which shows the age separately).
    var base: String = ""
    /// "Nm ago" for the newest watch in the group, nil when unknown.
    var ago: String? = nil
    /// Viewer name (alias-free, vName applied) and episode text such as "S1E3" or "S1E1 – S1E3". Used by the tile layout.
    var user: String = ""
    var episodeText: String = ""
}

/// "S1E3" for one episode, "S1E1 – S1E3" for a range, "" when there are no episode numbers.
func tileEpisodeText(_ b: PlexBucket) -> String {
    // Movies show the release year on this line, when the feed has one.
    if !b.isEpisode { return b.first.year.map { String($0) } ?? "" }
    guard let lo = b.low, let hi = b.high else { return "" }
    return lo == hi ? episodeLabel(lo) : "\(episodeLabel(lo)) – \(episodeLabel(hi))"
}

/// "Nm ago" from epoch seconds; nil when unknown. watchedAt is seconds, Format.timeAgo takes ms.
func agoText(_ seconds: Double?) -> String? {
    guard let seconds else { return nil }
    let text = Format.timeAgo(seconds * 1000)
    return text.isEmpty ? nil : text
}

/// Parses "S1E3" (or "S01E03") from an episode subtitle.
func episodeNumbers(_ text: String) -> (Int, Int)? {
    guard let match = text.firstMatch(of: /S(\d+)E(\d+)/),
          let season = Int(match.1), let episode = Int(match.2) else { return nil }
    return (season, episode)
}

func episodeLabel(_ n: (Int, Int)) -> String {
    "S\(n.0)E\(n.1)"
}

struct PlexBucket {
    let show: String
    let user: String
    let isEpisode: Bool
    let first: PlexItem
    var count: Int
    var low: (Int, Int)?
    var high: (Int, Int)?
    var oldest: Double?
    var latest: Double?
}

/// True when two watch times are within two hours of each other.
func withinTwoHours(_ a: Double?, _ b: Double?) -> Bool {
    guard let a, let b else { return false }
    return abs(a - b) <= 7200
}

/// Episodes of the same show by the same user merge only when watched within
/// two hours of each other. Movies and unrelated items stay separate.
func groupRecentPlex(_ items: [PlexItem]) -> [PlexGroup] {
    var buckets: [PlexBucket] = []
    for item in items {
        let sub = item.subtitle ?? ""
        let user = vName(item.user ?? "")
        var show = item.title
        var isEpisode = false
        if let r = sub.range(of: " - S", options: .backwards) {
            show = String(sub[..<r.lowerBound])
            isEpisode = true
        }
        let number = episodeNumbers(sub)
        let target = isEpisode ? buckets.firstIndex(where: { b in
            b.isEpisode && b.show == show && b.user == user && withinTwoHours(b.oldest, item.watchedAt)
        }) : nil
        if let idx = target {
            var b = buckets[idx]
            b.count += 1
            if let n = number {
                if b.low == nil || n < b.low! { b.low = n }
                if b.high == nil || n > b.high! { b.high = n }
            }
            if let t = item.watchedAt {
                b.oldest = min(b.oldest ?? t, t)
                b.latest = max(b.latest ?? t, t)
            }
            buckets[idx] = b
        } else {
            buckets.append(PlexBucket(show: show, user: user, isEpisode: isEpisode, first: item,
                                      count: 1, low: number, high: number, oldest: item.watchedAt, latest: item.watchedAt))
        }
    }
    return buckets.enumerated().map { idx, b in
        let item = b.first
        if b.count == 1 {
            let base = [b.user, item.subtitle].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " · ")
            return PlexGroup(id: "\(idx)", title: item.title, detail: base, poster: item.posterPath,
                             base: base, ago: agoText(item.watchedAt), user: b.user, episodeText: tileEpisodeText(b))
        }
        var base = "\(b.user) · \(b.count) episodes"
        if let lo = b.low, let hi = b.high {
            base += " · \(episodeLabel(lo)) – \(episodeLabel(hi))"
        }
        // Same text as before: the age is appended to detail as well.
        var detail = base
        if let latest = b.latest {
            detail += " · \(Format.timeAgo(latest * 1000))"
        }
        return PlexGroup(id: "\(idx)", title: b.show, detail: detail, poster: item.posterPath,
                         base: base, ago: agoText(b.latest), user: b.user, episodeText: tileEpisodeText(b))
    }
}
