import SwiftUI
import UIKit
import WidgetKit

// Layout variants for testing side by side. Each one is its own widget in the
// gallery. ABS artwork is always square; Plex posters keep their portrait shape.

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

/// Always square: the frame height follows the width.
struct SquareArt: View {
    let image: UIImage?
    var radius: CGFloat = 8
    /// When set, the cover is an exact square of this size (no aspect-ratio sizing).
    var size: CGFloat? = nil

    var body: some View {
        if let size {
            artwork
                .frame(width: size, height: size)
                .clipped()
                .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
        } else {
            flexible
        }
    }

    @ViewBuilder private var artwork: some View {
        if let image {
            Image(uiImage: image).resizable().scaledToFill()
        } else {
            Rectangle().fill(Color.white.opacity(0.08))
        }
    }

    private var flexible: some View {
        Color.clear
            .aspectRatio(1, contentMode: .fit)
            .overlay {
                // Pin the image to the measured square. Without this, scaledToFill
                // sizes itself from the source image's natural size and can overflow
                // or collapse the cover, which is what broke ABS Dense.
                GeometryReader { geo in
                    if let image {
                        Image(uiImage: image)
                            .resizable()
                            .scaledToFill()
                            .frame(width: geo.size.width, height: geo.size.height)
                            .clipped()
                    } else {
                        Rectangle().fill(Color.white.opacity(0.08))
                    }
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
    }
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

struct VBar: View {
    let value: Double
    let tint: Color

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(VPal.track)
                Capsule()
                    .fill(tint)
                    .frame(width: max(6, geo.size.width * CGFloat(min(1, max(0, value)))))
            }
        }
        .frame(height: 5)
    }
}

struct VLabel: View {
    let text: String
    let color: Color

    var body: some View {
        Text(text.uppercased())
            .font(.system(size: 10, weight: .semibold, design: .rounded))
            .tracking(1.2)
            .foregroundStyle(color)
    }
}

struct VRefresh: View {
    var dimmed = false

    var body: some View {
        Button(intent: RefreshWidgetsIntent()) {
            Image(systemName: "arrow.clockwise")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(.white.opacity(dimmed ? 0.35 : 0.8))
                .animation(.easeInOut(duration: 0.8), value: dimmed)
                .frame(width: 28, height: 28)
                .background(Circle().fill(Color.white.opacity(0.1)))
        }
        .buttonStyle(.plain)
    }
}

struct VHeader: View {
    let title: String
    let color: Color
    let icon: UIImage?

    var body: some View {
        HStack(spacing: 8) {
            if let icon {
                Image(uiImage: icon).resizable().scaledToFit().frame(width: 26, height: 26)
            }
            Text(title)
                .font(.system(size: 18, weight: .bold, design: .rounded))
                .foregroundStyle(color)
            Spacer()
            VRefresh()
        }
    }
}

struct VFoot: View {
    let date: Date
    var showsAge = false
    var dimmed = false

    var body: some View {
        ZStack(alignment: .leading) {
            Text(Format.updated(date))
                .font(.system(size: 10, weight: .medium, design: .rounded))
                .foregroundStyle(VPal.faint)
                .frame(maxWidth: .infinity)
            if showsAge {
                // Minutes only: "just now" under a minute, then "Nm ago". Set when the widget renders.
                Text(Format.timeAgo(date.timeIntervalSince1970 * 1000))
                    .font(.system(size: 9, weight: .medium, design: .rounded))
                    .foregroundStyle(dimmed ? VPal.faint : .white)
                    .animation(.easeInOut(duration: 0.8), value: dimmed)
            }
        }
    }
}

struct VEmpty: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.system(size: 13, weight: .medium, design: .rounded))
            .foregroundStyle(VPal.sub)
    }
}

struct ABSRecentLine: View {
    let item: RecentItem
    let image: UIImage?

    var body: some View {
        HStack(spacing: 10) {
            SquareArt(image: image, radius: 7, size: 34)
            VStack(alignment: .leading, spacing: 2) {
                Text(item.title)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                Text("\(vName(item.user)) · \(Int(item.progress * 100))% · \(Format.timeAgo(item.updatedAt))")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(VPal.sub)
                    .lineLimit(1)
            }
        }
    }
}

struct PlexRecentLine: View {
    let item: PlexItem
    let image: UIImage?
    let width: CGFloat
    let height: CGFloat

    var body: some View {
        HStack(spacing: 10) {
            VArt(image: image, width: width, height: height, radius: 5)
            VStack(alignment: .leading, spacing: 2) {
                Text(item.title)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                Text([item.user, item.subtitle].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " · "))
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(VPal.sub)
                    .lineLimit(1)
            }
        }
    }
}

// MARK: - Audiobookshelf variants

/// Hero: a large square cover for the current book, with a short recent list.
struct ABSHeroView: View {
    let entry: FeedEntry

    var body: some View {
        let audio = entry.feed?.audiobooks
        let book = audio?.reading?.first
        let recent = Array((audio?.recent ?? []).prefix(3))
        VStack(alignment: .leading, spacing: 12) {
            VHeader(title: "Audiobooks", color: VPal.abs, icon: bundledImage("header-icon", "png"))
            if let book {
                HStack(alignment: .center, spacing: 14) {
                    SquareArt(image: remoteImage(book.coverPath, in: entry.images), radius: 14, size: 136)
                    VStack(alignment: .leading, spacing: 8) {
                        Text(book.title)
                            .font(.system(size: 16, weight: .bold, design: .rounded))
                            .foregroundStyle(.white)
                            .lineLimit(2)
                        Spacer(minLength: 0)
                        VBar(value: book.progress, tint: VPal.abs)
                        Text("\(vName(book.user)) · \(Int(book.progress * 100))% · \(Format.duration(book.remainingSeconds ?? 0)) left")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(VPal.sub)
                            .lineLimit(1)
                    }
                }
                .frame(height: 136)
            } else {
                VEmpty(text: "Nothing being read")
            }
            Rectangle().fill(VPal.track).frame(height: 1)
            VLabel(text: "Recent", color: VPal.abs)
            VStack(alignment: .leading, spacing: 10) {
                ForEach(Array(recent.enumerated()), id: \.offset) { _, item in
                    ABSRecentLine(item: item, image: remoteImage(item.coverPath, in: entry.images))
                }
            }
            Spacer(minLength: 0)
            VFoot(date: entry.date)
        }
    }
}

/// Grid: a compact progress line, then a 3-column wall of square covers.
struct ABSGridView: View {
    let entry: FeedEntry

    var body: some View {
        let audio = entry.feed?.audiobooks
        let book = audio?.reading?.first
        let recent = Array((audio?.recent ?? []).prefix(6))
        let columns = Array(repeating: GridItem(.flexible(), spacing: 8), count: 3)
        VStack(alignment: .leading, spacing: 12) {
            VHeader(title: "Audiobooks", color: VPal.abs, icon: bundledImage("header-icon", "png"))
            if let book {
                VStack(alignment: .leading, spacing: 5) {
                    HStack {
                        Text(book.title)
                            .font(.system(size: 14, weight: .bold, design: .rounded))
                            .foregroundStyle(.white)
                            .lineLimit(1)
                        Spacer()
                        Text("\(Int(book.progress * 100))%")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(VPal.abs)
                    }
                    VBar(value: book.progress, tint: VPal.abs)
                    Text("\(vName(book.user)) · \(Format.duration(book.remainingSeconds ?? 0)) left")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(VPal.sub)
                        .lineLimit(1)
                }
            } else {
                VEmpty(text: "Nothing being read")
            }
            VLabel(text: "Recent", color: VPal.abs)
            LazyVGrid(columns: columns, spacing: 8) {
                ForEach(Array(recent.enumerated()), id: \.offset) { _, item in
                    SquareArt(image: remoteImage(item.coverPath, in: entry.images), radius: 8)
                }
            }
            Spacer(minLength: 0)
            VFoot(date: entry.date)
        }
    }
}

/// Minimal: text only, for the least visual noise.
struct ABSMinimalView: View {
    let entry: FeedEntry

    var body: some View {
        let audio = entry.feed?.audiobooks
        let book = audio?.reading?.first
        let recent = Array((audio?.recent ?? []).prefix(4))
        VStack(alignment: .leading, spacing: 12) {
            VHeader(title: "Audiobooks", color: VPal.abs, icon: bundledImage("header-icon", "png"))
            if let book {
                VStack(alignment: .leading, spacing: 4) {
                    Text(book.title)
                        .font(.system(size: 17, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                        .lineLimit(2)
                    Text("by \(book.author ?? "Unknown")")
                        .font(.system(size: 12))
                        .foregroundStyle(VPal.sub)
                        .lineLimit(1)
                    VBar(value: book.progress, tint: VPal.abs)
                        .padding(.vertical, 2)
                    Text("\(vName(book.user)) · \(Int(book.progress * 100))% · \(Format.duration(book.remainingSeconds ?? 0)) left")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(VPal.abs)
                        .lineLimit(1)
                }
            } else {
                VEmpty(text: "Nothing being read")
            }
            Rectangle().fill(VPal.track).frame(height: 1)
            VLabel(text: "Recent", color: VPal.abs)
            VStack(alignment: .leading, spacing: 8) {
                ForEach(Array(recent.enumerated()), id: \.offset) { _, item in
                    VStack(alignment: .leading, spacing: 1) {
                        Text(item.title)
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(.white)
                            .lineLimit(1)
                        Text("\(vName(item.user)) · \(Format.timeAgo(item.updatedAt))")
                            .font(.system(size: 11))
                            .foregroundStyle(VPal.sub)
                            .lineLimit(1)
                    }
                }
            }
            Spacer(minLength: 0)
            VFoot(date: entry.date)
        }
    }
}

/// Split: current book beside a total of recent listening time, then recent rows.
struct ABSSplitView: View {
    let entry: FeedEntry

    var body: some View {
        let audio = entry.feed?.audiobooks
        let book = audio?.reading?.first
        let recent = audio?.recent ?? []
        let total = recent.reduce(0.0) { $0 + ($1.listened ?? 0) }
        VStack(alignment: .leading, spacing: 12) {
            VHeader(title: "Audiobooks", color: VPal.abs, icon: bundledImage("header-icon", "png"))
            HStack(alignment: .top, spacing: 14) {
                SquareArt(image: remoteImage(book?.coverPath, in: entry.images), radius: 12, size: 118)
                VStack(alignment: .leading, spacing: 4) {
                    Text(book?.title ?? "Nothing being read")
                        .font(.system(size: 16, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                        .lineLimit(3)
                    Text(book?.author ?? "")
                        .font(.system(size: 12))
                        .foregroundStyle(VPal.sub)
                        .lineLimit(1)
                    Spacer(minLength: 0)
                    Text(Format.duration(total))
                        .font(.system(size: 24, weight: .bold, design: .rounded))
                        .foregroundStyle(VPal.abs)
                    Text("listened recently")
                        .font(.system(size: 11))
                        .foregroundStyle(VPal.faint)
                }
            }
            .frame(height: 118)
            Rectangle().fill(VPal.track).frame(height: 1)
            VLabel(text: "Recent", color: VPal.abs)
            VStack(alignment: .leading, spacing: 10) {
                ForEach(Array(recent.prefix(3).enumerated()), id: \.offset) { _, item in
                    ABSRecentLine(item: item, image: remoteImage(item.coverPath, in: entry.images))
                }
            }
            Spacer(minLength: 0)
            VFoot(date: entry.date)
        }
    }
}

/// Dense: the Plex Dense layout for Audiobookshelf. Square covers only.
/// "Nm ago" for a reading session that isn't live at refresh time; nil while it is.
func staleReadingAgo(_ lastUpdate: Double?, at date: Date) -> String? {
    guard let lastUpdate else { return nil }
    let ageMs = date.timeIntervalSince1970 * 1000 - lastUpdate
    return ageMs > 3 * 60_000 ? Format.timeAgo(lastUpdate) : nil
}

struct ABSDenseView: View {
    let entry: FeedEntry

    var body: some View {
        let audio = entry.feed?.audiobooks
        let reading = audio?.reading ?? []
        // Every active listener is shown. Recents shrink by two per active listener:
        // 0 active → 7, 1 → 5, 2 → 3, 3 → 1, 4+ → 0.
        let recent = Array((audio?.recent ?? []).prefix(max(0, 7 - 2 * reading.count)))
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                if let icon = bundledImage("header-icon", "png") {
                    Image(uiImage: icon).resizable().scaledToFit().frame(width: 20, height: 20)
                }
                Text("Audiobooks")
                    .font(.system(size: 15, weight: .bold, design: .rounded))
                    .foregroundStyle(VPal.abs)
                Spacer()
                VRefresh(dimmed: entry.pulsing)
            }
            if reading.isEmpty {
                VEmpty(text: "Nothing being read")
            } else {
                ForEach(Array(reading.enumerated()), id: \.offset) { _, book in
                    HStack(spacing: 10) {
                        SquareArt(image: remoteImage(book.coverPath, in: entry.images), radius: 5, size: 40)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(book.title)
                                .font(.system(size: 13, weight: .bold, design: .rounded))
                                .foregroundStyle(.white)
                                .lineLimit(1)
                            VBar(value: book.progress, tint: VPal.abs)
                            Text([
                                vName(book.user),
                                "\(Int(book.progress * 100))%",
                                "\(Format.duration(book.remainingSeconds ?? 0)) left",
                                staleReadingAgo(book.lastUpdate, at: entry.date),
                            ].compactMap { $0 }.joined(separator: " · "))
                                .font(.system(size: 10, weight: .semibold))
                                .foregroundStyle(VPal.abs)
                                .lineLimit(1)
                        }
                    }
                }
            }
            Rectangle().fill(VPal.track).frame(height: 1)
            VLabel(text: "Recent", color: VPal.abs)
            VStack(alignment: .leading, spacing: 5) {
                ForEach(Array(recent.enumerated()), id: \.offset) { _, item in
                    HStack(spacing: 8) {
                        SquareArt(image: remoteImage(item.coverPath, in: entry.images), radius: 5, size: 34)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(item.title)
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(.white)
                                .lineLimit(1)
                            Text("\(vName(item.user)) · \(Int(item.progress * 100))% · \(Format.timeAgo(item.updatedAt))")
                                .font(.system(size: 11, weight: .medium))
                                .foregroundStyle(VPal.sub)
                                .lineLimit(1)
                        }
                    }
                }
            }
            Spacer(minLength: 0)
            VFoot(date: entry.date, showsAge: true, dimmed: entry.pulsing)
        }
    }
}

// MARK: - Plex variants

/// Poster hero: a larger now-playing poster, with three recent items.
struct PlexPosterHeroView: View {
    let entry: FeedEntry

    var body: some View {
        let plex = entry.feed?.plex
        let now = plex?.nowPlaying?.first
        let recent = Array((plex?.recent ?? []).prefix(3))
        VStack(alignment: .leading, spacing: 12) {
            VHeader(title: "Plex", color: VPal.plex, icon: bundledImage("plex-logo", "webp"))
            if let now {
                HStack(alignment: .top, spacing: 14) {
                    VArt(image: remoteImage(now.posterPath, in: entry.images), width: 78, height: 117, radius: 8)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(now.title)
                            .font(.system(size: 16, weight: .bold, design: .rounded))
                            .foregroundStyle(.white)
                            .lineLimit(2)
                        Text(now.subtitle ?? "")
                            .font(.system(size: 12))
                            .foregroundStyle(VPal.sub)
                            .lineLimit(1)
                        Spacer(minLength: 0)
                        Text([now.user, now.progress].compactMap { $0 }.joined(separator: " · "))
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(VPal.plex)
                            .lineLimit(1)
                    }
                }
                .frame(height: 117)
            } else {
                VEmpty(text: "Nothing playing")
            }
            Rectangle().fill(VPal.track).frame(height: 1)
            VLabel(text: "Recently watched", color: VPal.plexRecent)
            VStack(alignment: .leading, spacing: 10) {
                ForEach(Array(recent.enumerated()), id: \.offset) { _, item in
                    PlexRecentLine(item: item, image: remoteImage(item.posterPath, in: entry.images), width: 24, height: 36)
                }
            }
            Spacer(minLength: 0)
            VFoot(date: entry.date)
        }
    }
}

/// One line in the recent list. Several episodes of the same show become one entry.
struct PlexGroup: Identifiable {
    let id: String
    let title: String
    let detail: String
    let poster: String?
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
            let detail = [b.user, item.subtitle].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " · ")
            return PlexGroup(id: "\(idx)", title: item.title, detail: detail, poster: item.posterPath)
        }
        var detail = "\(b.user) · \(b.count) episodes"
        if let lo = b.low, let hi = b.high {
            detail += " · \(episodeLabel(lo)) – \(episodeLabel(hi))"
        }
        // watchedAt is epoch seconds; Format.timeAgo takes milliseconds.
        if let latest = b.latest {
            detail += " · \(Format.timeAgo(latest * 1000))"
        }
        return PlexGroup(id: "\(idx)", title: b.show, detail: detail, poster: item.posterPath)
    }
}

/// Dense: the most listings. Compact header, small now-playing row, and grouped recent items.
struct PlexDenseView: View {
    let entry: FeedEntry

    var body: some View {
        let plex = entry.feed?.plex
        let playing = plex?.nowPlaying ?? []
        let groups = groupRecentPlex(plex?.recent ?? [])
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                if let logo = bundledImage("plex-logo", "webp") {
                    Image(uiImage: logo).resizable().scaledToFit().frame(width: 20, height: 20)
                }
                Text("Plex")
                    .font(.system(size: 15, weight: .bold, design: .rounded))
                    .foregroundStyle(VPal.plex)
                Spacer()
                VRefresh(dimmed: entry.pulsing)
            }
            if playing.isEmpty {
                VEmpty(text: "Nothing playing")
                Rectangle().fill(VPal.track).frame(height: 1)
                VLabel(text: "Recently watched", color: VPal.plexRecent)
                VStack(alignment: .leading, spacing: 3) {
                    ForEach(Array(groups.prefix(5))) { group in
                        recentRow(group)
                    }
                }
            } else {
                // One recent entry per currently-playing item, paired 1:1.
                ForEach(Array(playing.enumerated()), id: \.offset) { index, now in
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(spacing: 10) {
                            VArt(image: remoteImage(now.posterPath, in: entry.images), width: 40, height: 60, radius: 6)
                            VStack(alignment: .leading, spacing: 1) {
                                Text(now.title)
                                    .font(.system(size: 13, weight: .bold, design: .rounded))
                                    .foregroundStyle(.white)
                                    .lineLimit(1)
                                Text([now.user, now.progress].compactMap { $0 }.joined(separator: " · "))
                                    .font(.system(size: 10, weight: .semibold))
                                    .foregroundStyle(VPal.plex)
                                    .lineLimit(1)
                            }
                        }
                        if index < groups.count {
                            recentRow(groups[index])
                        }
                    }
                }
            }
            Spacer(minLength: 0)
            VFoot(date: entry.date, showsAge: true, dimmed: entry.pulsing)
        }
    }

    private func recentRow(_ group: PlexGroup) -> some View {
        HStack(spacing: 8) {
            VArt(image: remoteImage(group.poster, in: entry.images), width: 24, height: 36, radius: 5)
            VStack(alignment: .leading, spacing: 1) {
                Text(group.title)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                Text(group.detail)
                    .font(.system(size: 9, weight: .medium))
                    .foregroundStyle(VPal.sub)
                    .lineLimit(1)
            }
        }
    }
}

/// Poster grid: now playing plus a 3-column wall of recent posters.
struct PlexGridView: View {
    let entry: FeedEntry

    var body: some View {
        let plex = entry.feed?.plex
        let now = plex?.nowPlaying?.first
        let recent = Array((plex?.recent ?? []).prefix(6))
        let columns = Array(repeating: GridItem(.flexible(), spacing: 8), count: 3)
        VStack(alignment: .leading, spacing: 12) {
            VHeader(title: "Plex", color: VPal.plex, icon: bundledImage("plex-logo", "webp"))
            if let now {
                HStack(spacing: 12) {
                    VArt(image: remoteImage(now.posterPath, in: entry.images), width: 40, height: 60, radius: 6)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(now.title)
                            .font(.system(size: 14, weight: .bold, design: .rounded))
                            .foregroundStyle(.white)
                            .lineLimit(1)
                        Text([now.user, now.progress].compactMap { $0 }.joined(separator: " · "))
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(VPal.plex)
                            .lineLimit(1)
                    }
                }
            } else {
                VEmpty(text: "Nothing playing")
            }
            VLabel(text: "Recently watched", color: VPal.plexRecent)
            LazyVGrid(columns: columns, spacing: 8) {
                ForEach(Array(recent.enumerated()), id: \.offset) { _, item in
                    VArt(image: remoteImage(item.posterPath, in: entry.images), width: 54, height: 81, radius: 6)
                        .frame(maxWidth: .infinity)
                }
            }
            Spacer(minLength: 0)
            VFoot(date: entry.date)
        }
    }
}

/// Text: no artwork, five recent lines, so more fits.
struct PlexTextView: View {
    let entry: FeedEntry

    var body: some View {
        let plex = entry.feed?.plex
        let now = plex?.nowPlaying?.first
        let recent = Array((plex?.recent ?? []).prefix(5))
        VStack(alignment: .leading, spacing: 12) {
            VHeader(title: "Plex", color: VPal.plex, icon: bundledImage("plex-logo", "webp"))
            if let now {
                VStack(alignment: .leading, spacing: 3) {
                    Text(now.title)
                        .font(.system(size: 17, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                        .lineLimit(2)
                    Text(now.subtitle ?? "")
                        .font(.system(size: 12))
                        .foregroundStyle(VPal.sub)
                        .lineLimit(1)
                    Text([now.user, now.progress].compactMap { $0 }.joined(separator: " · "))
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(VPal.plex)
                        .lineLimit(1)
                }
            } else {
                VEmpty(text: "Nothing playing")
            }
            Rectangle().fill(VPal.track).frame(height: 1)
            VLabel(text: "Recently watched", color: VPal.plexRecent)
            VStack(alignment: .leading, spacing: 5) {
                ForEach(Array(recent.enumerated()), id: \.offset) { _, item in
                    VStack(alignment: .leading, spacing: 1) {
                        Text(item.title)
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(.white)
                            .lineLimit(1)
                        Text([item.user, item.subtitle].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " · "))
                            .font(.system(size: 11))
                            .foregroundStyle(VPal.sub)
                            .lineLimit(1)
                    }
                }
            }
            Spacer(minLength: 0)
            VFoot(date: entry.date)
        }
    }
}

// MARK: - Widget registration helpers

func absVariant<V: View>(kind: String, name: String, content: @escaping (FeedEntry) -> V) -> some WidgetConfiguration {
    StaticConfiguration(kind: kind, provider: FeedProvider()) { entry in
        content(entry)
            .padding(16)
            .containerBackground(VPal.absBG, for: .widget)
    }
    .configurationDisplayName(name)
    .description(name)
    .supportedFamilies([.systemLarge])
}

func plexVariant<V: View>(kind: String, name: String, content: @escaping (FeedEntry) -> V) -> some WidgetConfiguration {
    StaticConfiguration(kind: kind, provider: FeedProvider()) { entry in
        content(entry)
            .padding(16)
            .containerBackground(VPal.plexBG, for: .widget)
    }
    .configurationDisplayName(name)
    .description(name)
    .supportedFamilies([.systemLarge])
}

struct ABSHeroWidget: Widget {
    let kind = "ABSHeroWidget"
    var body: some WidgetConfiguration {
        // contentMarginsDisabled removes WidgetKit's default inset so the padding below is the real margin.
        StaticConfiguration(kind: kind, provider: FeedProvider()) { entry in
            ABSHeroView(entry: entry)
                .padding(EdgeInsets(top: 8, leading: 10, bottom: 8, trailing: 8))
                .containerBackground(VPal.absBG, for: .widget)
        }
        .configurationDisplayName("Audiobookshelf · Hero")
        .description("Audiobookshelf · Hero")
        .supportedFamilies([.systemLarge])
        .contentMarginsDisabled()
    }
}

struct ABSGridWidget: Widget {
    let kind = "ABSGridWidget"
    var body: some WidgetConfiguration {
        absVariant(kind: kind, name: "Audiobookshelf · Grid") { ABSGridView(entry: $0) }
    }
}

struct ABSDenseWidget: Widget {
    let kind = "ABSDenseWidget"
    var body: some WidgetConfiguration {
        // contentMarginsDisabled removes WidgetKit's default inset so the padding below is the real margin.
        StaticConfiguration(kind: kind, provider: FeedProvider()) { entry in
            ABSDenseView(entry: entry)
                .padding(EdgeInsets(top: 8, leading: 10, bottom: 8, trailing: 8))
                .containerBackground(VPal.absBG, for: .widget)
        }
        .configurationDisplayName("Audiobookshelf · Dense")
        .description("Audiobookshelf · Dense")
        .supportedFamilies([.systemLarge])
        .contentMarginsDisabled()
    }
}

struct ABSSplitWidget: Widget {
    let kind = "ABSSplitWidget"
    var body: some WidgetConfiguration {
        absVariant(kind: kind, name: "Audiobookshelf · Split") { ABSSplitView(entry: $0) }
    }
}

struct PlexPosterHeroWidget: Widget {
    let kind = "PlexPosterHeroWidget"
    var body: some WidgetConfiguration {
        plexVariant(kind: kind, name: "Plex · Poster Hero") { PlexPosterHeroView(entry: $0) }
    }
}

struct PlexDenseWidget: Widget {
    let kind = "PlexDenseWidget"
    var body: some WidgetConfiguration {
        // contentMarginsDisabled removes WidgetKit's default inset so the padding below is the real margin.
        StaticConfiguration(kind: kind, provider: FeedProvider()) { entry in
            PlexDenseView(entry: entry)
                .padding(EdgeInsets(top: 8, leading: 10, bottom: 8, trailing: 8))
                .containerBackground(VPal.plexBG, for: .widget)
        }
        .configurationDisplayName("Plex · Dense")
        .description("Plex · Dense")
        .supportedFamilies([.systemLarge])
        .contentMarginsDisabled()
    }
}

struct PlexGridWidget: Widget {
    let kind = "PlexGridWidget"
    var body: some WidgetConfiguration {
        plexVariant(kind: kind, name: "Plex · Grid") { PlexGridView(entry: $0) }
    }
}

