import AppIntents
import SwiftUI
import UIKit
import WidgetKit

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

enum Palette {
    static let audiobookAccent = Color(hex: "8f9bff")
    static let plexAccent = Color(hex: "f0b43c")
    static let plexRecentAccent = Color(hex: "d9822b")
    static let track = Color.white.opacity(0.12)
    static let subtle = Color.white.opacity(0.62)
    static let faint = Color.white.opacity(0.42)

    static let audiobookBackground = LinearGradient(
        colors: [Color(hex: "262850"), Color(hex: "141427")],
        startPoint: .top, endPoint: .bottom
    )
    static let plexBackground = LinearGradient(
        colors: [Color(hex: "2a2a2e"), Color(hex: "121214")],
        startPoint: .top, endPoint: .bottom
    )
}

func bundledImage(_ name: String, _ ext: String) -> UIImage? {
    guard let url = Bundle.main.url(forResource: name, withExtension: ext),
          let data = try? Data(contentsOf: url) else { return nil }
    return UIImage(data: data)
}

func remoteImage(_ path: String?, in images: [String: Data]) -> UIImage? {
    guard let path, let data = images[path] else { return nil }
    return UIImage(data: data)
}

// MARK: - Shared pieces

struct Artwork: View {
    let image: UIImage?
    let width: CGFloat
    let height: CGFloat
    var corner: CGFloat = 8

    var body: some View {
        Group {
            if let image {
                Image(uiImage: image).resizable().scaledToFill()
            } else {
                Rectangle()
                    .fill(Color.white.opacity(0.08))
                    .overlay(Image(systemName: "photo").foregroundStyle(Palette.faint))
            }
        }
        .frame(width: width, height: height)
        .clipShape(RoundedRectangle(cornerRadius: corner, style: .continuous))
        .shadow(color: .black.opacity(0.35), radius: 4, y: 2)
    }
}

struct ProgressBar: View {
    let value: Double
    let tint: Color

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(Palette.track)
                Capsule()
                    .fill(tint)
                    .frame(width: max(6, geo.size.width * CGFloat(min(1, max(0, value)))))
            }
        }
        .frame(height: 5)
    }
}

struct SectionLabel: View {
    let text: String
    let color: Color

    var body: some View {
        Text(text.uppercased())
            .font(.system(size: 11, weight: .semibold, design: .rounded))
            .tracking(1.4)
            .foregroundStyle(color)
    }
}

struct RefreshButton: View {
    var body: some View {
        Button(intent: RefreshWidgetsIntent()) {
            Image(systemName: "arrow.clockwise")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(.white.opacity(0.8))
                .frame(width: 30, height: 30)
                .background(Circle().fill(Color.white.opacity(0.1)))
        }
        .buttonStyle(.plain)
    }
}

struct UpdatedFooter: View {
    let date: Date

    var body: some View {
        Text(Format.updated(date))
            .font(.system(size: 11, weight: .medium, design: .rounded))
            .foregroundStyle(Palette.faint)
            .frame(maxWidth: .infinity)
    }
}

struct EmptyLine: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.system(size: 14, weight: .medium, design: .rounded))
            .foregroundStyle(Palette.subtle)
    }
}

// MARK: - Audiobookshelf

struct AudiobookshelfView: View {
    let entry: FeedEntry

    var body: some View {
        let audio = entry.feed?.audiobooks
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 10) {
                if let icon = bundledImage("header-icon", "png") {
                    Image(uiImage: icon)
                        .resizable()
                        .scaledToFit()
                        .frame(width: 30, height: 30)
                        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                }
                Text("Audiobooks")
                    .font(.system(size: 20, weight: .bold, design: .rounded))
                    .foregroundStyle(Palette.audiobookAccent)
                Spacer()
            }

            if let audio {
                let reading = audio.reading ?? []
                let recent = Array((audio.recent ?? []).prefix(3))

                VStack(alignment: .leading, spacing: 10) {
                    SectionLabel(text: "Currently reading", color: Palette.audiobookAccent)
                    if let first = reading.first {
                        ReadingCard(item: first, image: remoteImage(first.coverPath, in: entry.images))
                    } else {
                        EmptyLine(text: "Nothing being read")
                    }
                }

                Rectangle().fill(Palette.track).frame(height: 1)

                VStack(alignment: .leading, spacing: 10) {
                    SectionLabel(text: "Recent sessions", color: Palette.audiobookAccent)
                    if recent.isEmpty {
                        EmptyLine(text: "No recent sessions")
                    }
                    ForEach(Array(recent.enumerated()), id: \.offset) { _, item in
                        RecentRow(item: item, image: remoteImage(item.coverPath, in: entry.images))
                    }
                }
            } else {
                EmptyLine(text: "Offline")
            }

            Spacer(minLength: 0)
            UpdatedFooter(date: entry.date)
        }
        .padding(18)
        .overlay(alignment: .topTrailing) {
            RefreshButton().padding(8)
        }
    }
}

struct ReadingCard: View {
    let item: ReadingItem
    let image: UIImage?

    var body: some View {
        let pct = Int(item.progress * 100)
        let left = Format.duration(item.remainingSeconds ?? 0)

        HStack(alignment: .top, spacing: 14) {
            Artwork(image: image, width: 74, height: 110, corner: 10)
            VStack(alignment: .leading, spacing: 4) {
                Text(item.title)
                    .font(.system(size: 16, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                    .lineLimit(2)
                Text(item.author ?? "Unknown author")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(Palette.subtle)
                    .lineLimit(1)
                Spacer(minLength: 6)
                ProgressBar(value: item.progress, tint: Palette.audiobookAccent)
                HStack {
                    Text(item.user)
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(Palette.audiobookAccent)
                    Spacer()
                    Text("\(pct)% · \(left) left")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(Palette.faint)
                }
            }
        }
    }
}

struct RecentRow: View {
    let item: RecentItem
    let image: UIImage?

    var body: some View {
        HStack(spacing: 12) {
            Artwork(image: image, width: 36, height: 36, corner: 7)
            VStack(alignment: .leading, spacing: 2) {
                Text(item.title)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                Text("\(item.user) · \(Int(item.progress * 100))% · \(Format.timeAgo(item.updatedAt))")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(Palette.subtle)
                    .lineLimit(1)
            }
        }
    }
}

// MARK: - Plex

struct PlexView: View {
    let entry: FeedEntry

    var body: some View {
        let plex = entry.feed?.plex
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 10) {
                if let logo = bundledImage("plex-logo", "webp") {
                    Image(uiImage: logo)
                        .resizable()
                        .scaledToFit()
                        .frame(width: 30, height: 30)
                }
                Text("Plex")
                    .font(.system(size: 20, weight: .bold, design: .rounded))
                    .foregroundStyle(Palette.plexAccent)
                Spacer()
            }

            if let plex {
                let playing = plex.nowPlaying ?? []
                let recent = Array((plex.recent ?? []).prefix(3))

                VStack(alignment: .leading, spacing: 10) {
                    SectionLabel(text: "Now playing", color: Palette.plexAccent)
                    if let first = playing.first {
                        PlexNowPlayingRow(item: first, image: remoteImage(first.posterPath, in: entry.images))
                        if playing.count > 1 {
                            Text("+\(playing.count - 1) more")
                                .font(.system(size: 11, weight: .medium))
                                .foregroundStyle(Palette.faint)
                        }
                    } else {
                        EmptyLine(text: "Nothing playing")
                    }
                }

                Rectangle().fill(Palette.track).frame(height: 1)

                VStack(alignment: .leading, spacing: 10) {
                    SectionLabel(text: "Recently watched", color: Palette.plexRecentAccent)
                    if recent.isEmpty {
                        EmptyLine(text: "No history")
                    }
                    ForEach(Array(recent.enumerated()), id: \.offset) { _, item in
                        PlexRecentRow(item: item, image: remoteImage(item.posterPath, in: entry.images))
                    }
                }
            } else {
                EmptyLine(text: "Offline")
            }

            Spacer(minLength: 0)
            UpdatedFooter(date: entry.date)
        }
        .padding(18)
        .overlay(alignment: .topTrailing) {
            RefreshButton().padding(8)
        }
    }
}

struct PlexNowPlayingRow: View {
    let item: PlexItem
    let image: UIImage?

    var body: some View {
        HStack(alignment: .center, spacing: 14) {
            Artwork(image: image, width: 46, height: 68, corner: 8)
            VStack(alignment: .leading, spacing: 3) {
                Text(item.title)
                    .font(.system(size: 16, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                if let subtitle = item.subtitle, !subtitle.isEmpty {
                    Text(subtitle)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(Palette.subtle)
                        .lineLimit(1)
                }
                Text([item.user, item.progress].compactMap { $0 }.joined(separator: " · "))
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(Palette.plexAccent)
                    .lineLimit(1)
            }
        }
    }
}

struct PlexRecentRow: View {
    let item: PlexItem
    let image: UIImage?

    var body: some View {
        HStack(spacing: 12) {
            Artwork(image: image, width: 28, height: 40, corner: 6)
            VStack(alignment: .leading, spacing: 2) {
                Text(item.title)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                Text([item.user, item.subtitle].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " · "))
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(Palette.subtle)
                    .lineLimit(1)
            }
        }
    }
}
