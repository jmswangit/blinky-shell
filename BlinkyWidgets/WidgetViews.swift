import AppIntents
import SwiftUI
import UIKit
import WidgetKit

// The server renders on a 1000 x 1000 canvas. These views use the same
// coordinates and sizes, scaled to the widget, so the layout matches the
// existing images.

extension Color {
    init(hex: String) {
        let value = UInt64(hex, radix: 16) ?? 0
        self.init(
            red: Double((value >> 16) & 0xFF) / 255,
            green: Double((value >> 8) & 0xFF) / 255,
            blue: Double(value & 0xFF) / 255
        )
    }
}

/// Rough line count for wrapped text, used to stack rows the way the canvas did.
func estimatedLines(_ text: String, fontSize: CGFloat, maxWidth: CGFloat, maxLines: Int) -> Int {
    let charWidth = fontSize * 0.55
    let perLine = max(1, Int(maxWidth / charWidth))
    let lines = Int((Double(text.count) / Double(perLine)).rounded(.up))
    return min(maxLines, max(1, lines))
}

/// Email-style usernames are shortened to the part before "@" so rows don't truncate.
func displayName(_ name: String) -> String {
    name.components(separatedBy: "@").first ?? name
}

/// Marks the bundle this code is compiled into. In the widget that is the extension;
/// in the preview tests it is the test bundle. Bundle.main is the test host there.
private final class BundleMarker {}

func bundledImage(_ name: String, _ ext: String) -> UIImage? {
    for bundle in [Bundle.main, Bundle(for: BundleMarker.self)] {
        if let url = bundle.url(forResource: name, withExtension: ext),
           let data = try? Data(contentsOf: url),
           let image = UIImage(data: data) {
            return image
        }
    }
    return nil
}

func remoteImage(_ path: String?, in images: [String: Data]) -> UIImage? {
    guard let path, let data = images[path] else { return nil }
    return UIImage(data: data)
}

/// Places a view at canvas coordinates (x, y), scaled by `s`.
struct Placed<Content: View>: View {
    let x: CGFloat
    let y: CGFloat
    let s: CGFloat
    @ViewBuilder let content: () -> Content

    var body: some View {
        content().offset(x: x * s, y: y * s)
    }
}

struct PosterBox: View {
    let image: UIImage?
    let width: CGFloat
    let height: CGFloat
    let fill: Color
    let s: CGFloat

    var body: some View {
        Group {
            if let image {
                Image(uiImage: image).resizable().scaledToFill()
            } else {
                Rectangle().fill(fill)
            }
        }
        .frame(width: width * s, height: height * s)
        .clipped()
    }
}

// MARK: - Audiobookshelf

struct AudiobookshelfView: View {
    let entry: FeedEntry

    var body: some View {
        GeometryReader { geo in
            let s = geo.size.width / 1000
            ZStack(alignment: .topLeading) {
                if let audio = entry.feed?.audiobooks {
                    AudiobookshelfCanvas(audio: audio, images: entry.images, date: entry.date, s: s)
                } else {
                    Placed(x: 34, y: 40, s: s) {
                        Text("Offline").font(.system(size: 36 * s, weight: .semibold))
                            .foregroundColor(Color(hex: "8888aa"))
                    }
                }
                Placed(x: 900, y: 30, s: s) { RefreshButton(s: s) }
            }
            .frame(width: geo.size.width, height: geo.size.height, alignment: .topLeading)
        }
    }
}

struct AudiobookshelfCanvas: View {
    let audio: AudiobookFeed
    let images: [String: Data]
    let date: Date
    let s: CGFloat

    var body: some View {
        let header = bundledImage("header-icon", "png")
        let readers = Array((audio.reading ?? []).prefix(5))
        let recent = audio.recent ?? []

        // Header
        Placed(x: 34, y: 34, s: s) {
            PosterBox(image: header, width: 70, height: 70, fill: Color(hex: "2a2a4e"), s: s)
        }
        Placed(x: 124, y: 46, s: s) {
            Text("Audiobooks").font(.system(size: 38 * s, weight: .bold))
                .foregroundColor(Color(hex: "7c8aff"))
        }

        // Column labels
        Placed(x: 34, y: 128, s: s) {
            Text("CURRENTLY READING").font(.system(size: 26 * s, weight: .bold))
                .foregroundColor(Color(hex: "7c8aff"))
        }
        Placed(x: 520, y: 128, s: s) {
            Text("RECENT SESSIONS").font(.system(size: 26 * s, weight: .bold))
                .foregroundColor(Color(hex: "7c8aff"))
        }

        // Left: currently reading
        let textX: CGFloat = 34 + 92 + 14
        let textMax: CGFloat = 520 - textX - 12
        let readingRows = readingLayout(readers: readers, textMax: textMax)
        ForEach(Array(readingRows.enumerated()), id: \.offset) { _, row in
            let item = row.item
            let pct = Int(item.progress * 100)
            let remaining = (item.remainingSeconds ?? 0)

            Placed(x: 34, y: row.y, s: s) {
                PosterBox(image: remoteImage(item.coverPath, in: images), width: 92, height: 92,
                          fill: Color(hex: "2a2a4e"), s: s)
            }
            // Progress bar under the cover
            Placed(x: 34, y: row.y + 100, s: s) {
                ZStack(alignment: .leading) {
                    Capsule().fill(Color(hex: "2a2a4e")).frame(width: 92 * s, height: 8 * s)
                    Capsule().fill(Color(hex: "7cb8ff"))
                        .frame(width: max(8 * s, 92 * s * CGFloat(min(1, max(0, item.progress)))), height: 8 * s)
                }
            }
            Placed(x: textX, y: row.y, s: s) {
                Text(item.user).font(.system(size: 22 * s, weight: .medium))
                    .foregroundColor(Color(hex: "7c8aff"))
            }
            Placed(x: textX, y: row.y + 30, s: s) {
                Text(item.title).font(.system(size: 27 * s, weight: .bold))
                    .foregroundColor(.white)
                    .lineLimit(row.titleLines)
                    .frame(width: textMax * s, alignment: .leading)
            }
            Placed(x: textX, y: row.authorY, s: s) {
                Text("by \(item.author ?? "Unknown")").font(.system(size: 20 * s))
                    .foregroundColor(Color(hex: "aaaacc"))
                    .lineLimit(1)
                    .frame(width: textMax * s, alignment: .leading)
            }
            Placed(x: textX, y: row.authorY + 26, s: s) {
                Text("\(pct)% · \(Format.duration(remaining)) left · \(Format.timeAgo(item.lastUpdate))")
                    .font(.system(size: 18 * s))
                    .foregroundColor(Color(hex: "8888aa"))
                    .lineLimit(1)
                    .frame(width: textMax * s, alignment: .leading)
            }
        }

        // Right: recent sessions
        let rTextX: CGFloat = 520 + 56 + 14
        let rTextMax: CGFloat = 1000 - rTextX - 10
        let recentRows = recentLayout(items: recent)
        ForEach(Array(recentRows.enumerated()), id: \.offset) { _, row in
            let item = row.item
            Placed(x: 520, y: row.y, s: s) {
                PosterBox(image: remoteImage(item.coverPath, in: images), width: 56, height: 56,
                          fill: Color(hex: "2a2a4e"), s: s)
            }
            Placed(x: rTextX, y: row.y, s: s) {
                Text(item.title).font(.system(size: 24 * s))
                    .foregroundColor(.white)
                    .lineLimit(row.titleLines)
                    .frame(width: rTextMax * s, alignment: .leading)
            }
            Placed(x: rTextX, y: row.y + CGFloat(row.titleLines) * 30 + 4, s: s) {
                Text("\(displayName(item.user)) • \(Int(item.progress * 100))% • \(Format.timeAgo(item.updatedAt))")
                    .font(.system(size: 20 * s))
                    .foregroundColor(Color(hex: "8888aa"))
                    .lineLimit(1)
                    .frame(width: rTextMax * s, alignment: .leading)
            }
        }

        // Footer
        Placed(x: 0, y: 940, s: s) {
            Text(Format.updated(date))
                .font(.system(size: 20 * s))
                .foregroundColor(Color(hex: "555577"))
                .frame(width: 1000 * s)
                .multilineTextAlignment(.center)
        }
    }

    private struct ReadingRow {
        let item: ReadingItem
        let y: CGFloat
        let titleLines: Int
        let authorY: CGFloat
    }

    private func readingLayout(readers: [ReadingItem], textMax: CGFloat) -> [ReadingRow] {
        var rows: [ReadingRow] = []
        var y: CGFloat = 170
        for item in readers {
            let lines = estimatedLines(item.title, fontSize: 27, maxWidth: textMax, maxLines: 2)
            let titleH = CGFloat(lines) * 34
            let rowH = 30 + titleH + 6 + 26 + 22 + 14
            if y + rowH > 960 { break }
            rows.append(ReadingRow(item: item, y: y, titleLines: lines, authorY: y + 30 + titleH + 6))
            y += rowH
        }
        return rows
    }

    private struct RecentRow {
        let item: RecentItem
        let y: CGFloat
        let titleLines: Int
    }

    private func recentLayout(items: [RecentItem]) -> [RecentRow] {
        var rows: [RecentRow] = []
        var y: CGFloat = 170
        let maxWidth: CGFloat = 1000 - (520 + 56 + 14) - 10
        for item in items.prefix(7) {
            if y + 110 > 960 { break }
            let lines = estimatedLines(item.title, fontSize: 24, maxWidth: maxWidth, maxLines: 2)
            rows.append(RecentRow(item: item, y: y, titleLines: lines))
            y += 110
        }
        return rows
    }
}

// MARK: - Plex

struct PlexView: View {
    let entry: FeedEntry

    var body: some View {
        GeometryReader { geo in
            let s = geo.size.width / 1000
            ZStack(alignment: .topLeading) {
                if let plex = entry.feed?.plex {
                    PlexCanvas(plex: plex, images: entry.images, date: entry.date, s: s)
                } else {
                    Placed(x: 40, y: 230, s: s) {
                        Text("Offline").font(.system(size: 36 * s, weight: .semibold))
                            .foregroundColor(Color(hex: "888888"))
                    }
                }
                Placed(x: 900, y: 30, s: s) { RefreshButton(s: s) }
            }
            .frame(width: geo.size.width, height: geo.size.height, alignment: .topLeading)
        }
    }
}

struct PlexCanvas: View {
    let plex: PlexFeed
    let images: [String: Data]
    let date: Date
    let s: CGFloat

    var body: some View {
        let playing = Array((plex.nowPlaying ?? []).prefix(4))
        let recent = Array((plex.recent ?? []).prefix(10))
        let layout = PlexLayout(playingCount: playing.count, recentCount: recent.count)

        // Logo
        if let logo = bundledImage("plex-logo", "webp") {
            Placed(x: 40, y: 40, s: s) {
                Image(uiImage: logo).resizable().scaledToFit()
                    .frame(width: 150 * s, height: 150 * s)
            }
        }

        // Now playing heading
        Placed(x: 40, y: 230, s: s) {
            Text("NOW PLAYING").font(.system(size: 40 * s, weight: .bold))
                .foregroundColor(Color(hex: "e5a00d"))
        }
        if playing.isEmpty {
            Placed(x: 40, y: layout.nowPlayingStart, s: s) {
                Text("Nothing playing").font(.system(size: 26 * s))
                    .foregroundColor(Color(hex: "888888"))
            }
        }
        ForEach(Array(playing.enumerated()), id: \.offset) { index, item in
            row(item: item, y: layout.nowPlayingStart + CGFloat(index) * 104,
                poster: (66, 96), nowPlaying: true)
        }

        // Divider
        Placed(x: 40, y: layout.dividerY, s: s) {
            Rectangle().fill(Color(hex: "333333")).frame(width: 920 * s, height: 2 * s)
        }

        // Recently watched heading
        Placed(x: 40, y: layout.recentHeadingY, s: s) {
            Text("RECENTLY WATCHED").font(.system(size: 40 * s, weight: .bold))
                .foregroundColor(Color(hex: "cc7b19"))
        }
        if recent.isEmpty {
            Placed(x: 40, y: layout.recentStart, s: s) {
                Text("No history").font(.system(size: 26 * s))
                    .foregroundColor(Color(hex: "888888"))
            }
        }
        ForEach(Array(recent.prefix(layout.recentRows).enumerated()), id: \.offset) { index, item in
            row(item: item, y: layout.recentStart + CGFloat(index) * 72,
                poster: (46, 64), nowPlaying: false)
        }

        // Footer
        Placed(x: 0, y: 940, s: s) {
            Text(Format.updated(date))
                .font(.system(size: 20 * s))
                .foregroundColor(Color(hex: "888888"))
                .frame(width: 1000 * s)
                .multilineTextAlignment(.center)
        }
    }

    @ViewBuilder
    private func row(item: PlexItem, y: CGFloat, poster: (CGFloat, CGFloat), nowPlaying: Bool) -> some View {
        let textX: CGFloat = 40 + poster.0 + 16
        Placed(x: 40, y: y, s: s) {
            PosterBox(image: remoteImage(item.posterPath, in: images), width: poster.0, height: poster.1,
                      fill: Color(hex: "2a2a2e"), s: s)
        }
        if nowPlaying {
            Placed(x: textX, y: y, s: s) {
                Text(item.title).font(.system(size: 32 * s, weight: .semibold))
                    .foregroundColor(.white).lineLimit(1)
            }
            if let subtitle = item.subtitle, !subtitle.isEmpty {
                Placed(x: textX, y: y + 40, s: s) {
                    Text(subtitle).font(.system(size: 23 * s))
                        .foregroundColor(Color(hex: "bbbbbb")).lineLimit(1)
                }
            }
            Placed(x: textX, y: y + 70, s: s) {
                Text(item.user.map { "\($0) • \(item.progress ?? "")" } ?? (item.progress ?? ""))
                    .font(.system(size: 21 * s))
                    .foregroundColor(Color(hex: "e5a00d")).lineLimit(1)
            }
        } else {
            Placed(x: textX, y: y, s: s) {
                Text(item.title).font(.system(size: 26 * s))
                    .foregroundColor(.white).lineLimit(1)
            }
            Placed(x: textX, y: y + 32, s: s) {
                let userPart = item.user.map { "\($0) • " } ?? ""
                Text("\(userPart)\(item.subtitle ?? "")")
                    .font(.system(size: 22 * s))
                    .foregroundColor(Color(hex: "bbbbbb")).lineLimit(1)
            }
        }
    }
}

/// Vertical positions for the Plex layout, following the canvas spacing.
struct PlexLayout {
    let nowPlayingStart: CGFloat = 284
    let dividerY: CGFloat
    let recentHeadingY: CGFloat
    let recentStart: CGFloat
    let recentRows: Int

    init(playingCount: Int, recentCount: Int) {
        let playingHeight = CGFloat(max(1, playingCount)) * 104
        // Matches the canvas: a single "Nothing playing" line takes 54pt, rows take 104pt each.
        let afterPlaying = nowPlayingStart + (playingCount == 0 ? 54 : playingHeight)
        dividerY = afterPlaying + 10
        recentHeadingY = dividerY + 2 + 24
        recentStart = recentHeadingY + 54
        recentRows = max(0, min(recentCount, Int((940 - recentStart) / 72)))
    }
}
