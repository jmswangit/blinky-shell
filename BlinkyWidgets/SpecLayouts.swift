import SwiftUI
import UIKit
import WidgetKit

// Approved layout spec (widget-layout-spec.md): one ABS widget and one Plex widget,
// systemLarge. Canvas 364x382. Content box 340x362 after 12 pt side and 10 pt top/bottom margins.
// Rows area is 314 pt: header 20, gap 8, rows 314, footer gap 6 + 14.

enum SpecMetrics {
    static let insets = EdgeInsets(top: 10, leading: 12, bottom: 10, trailing: 12)
    static let rowsHeight: CGFloat = 314
    static let rowGap: CGFloat = 6
    static let sectionGap: CGFloat = 8
    static let headerHeight: CGFloat = 20
    static let footerGap: CGFloat = 6
    static let footerHeight: CGFloat = 14
    static let moreHeight: CGFloat = 14
    /// Pitch of a 34 pt recent row including its gap.
    static let recentPitch: CGFloat = 40

    /// Spec formula: floor((remaining + 6) / 40), capped and floored.
    static func recentCount(remaining: CGFloat, cap: Int, minimum: Int) -> Int {
        let fit = Int((remaining + rowGap) / recentPitch)
        return min(cap, max(minimum, fit))
    }
}

/// "Nm ago" from epoch milliseconds (ABS feed fields are ms; Plex watchedAt is seconds, see agoText).
func specAgoMs(_ ms: Double?) -> String? {
    guard let ms else { return nil }
    let text = Format.timeAgo(ms)
    return text.isEmpty ? nil : text
}

enum SpecText {
    static func footer(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "HH:mm"
        return "Updated \(formatter.string(from: date))"
    }

    static func percent(_ progress: Double) -> String {
        "\(Int(progress * 100))%"
    }
}

/// Refresh button sized for the 20 pt header.
struct SpecRefresh: View {
    var dimmed = false

    var body: some View {
        Button(intent: RefreshWidgetsIntent()) {
            Image(systemName: "arrow.clockwise")
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(.white.opacity(dimmed ? 0.35 : 0.8))
                .animation(.easeInOut(duration: 0.8), value: dimmed)
                .frame(width: 20, height: 20)
                .background(Circle().fill(Color.white.opacity(0.1)))
        }
        .buttonStyle(.plain)
    }
}

struct SpecHeader: View {
    /// Custom logo, drawn at 18 pt before the title (the header is 20 pt tall).
    var icon: UIImage? = nil
    let title: String
    let trailing: String
    let color: Color
    var dimmed = false

    var body: some View {
        HStack(spacing: 8) {
            if let icon {
                Image(uiImage: icon)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 18, height: 18)
            }
            Text(title)
                .font(.system(size: 15, weight: .bold, design: .rounded))
                .foregroundStyle(color)
                .widgetAccentable()
            Spacer(minLength: 4)
            Text(trailing)
                .font(.system(size: 10, weight: .medium, design: .rounded))
                .foregroundStyle(VPal.sub)
                .lineLimit(1)
            SpecRefresh(dimmed: dimmed)
        }
        .frame(height: SpecMetrics.headerHeight)
    }
}

/// "Updated HH:mm" footer, 14 pt tall, 6 pt below the rows.
struct SpecFooter: View {
    let date: Date

    var body: some View {
        Text(SpecText.footer(date))
            .font(.system(size: 10, weight: .medium, design: .rounded))
            .foregroundStyle(VPal.sub)
            .frame(maxWidth: .infinity, alignment: .leading)
            .frame(height: SpecMetrics.footerHeight)
            .padding(.top, SpecMetrics.footerGap)
    }
}

struct SpecNoData: View {
    var body: some View {
        Text("No data yet")
            .font(.system(size: 10, weight: .medium, design: .rounded))
            .foregroundStyle(VPal.sub)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

// MARK: - Shared v12 frame

/// widget-design-review-v12: a fixed 2×2 frame of 167×96 slots, 198 pt tall, with 8 pt to the recents.
enum SpecFrame {
    static let slotWidth: CGFloat = 167
    static let slotHeight: CGFloat = 96
    static let gap: CGFloat = 6
    static let height: CGFloat = 198
    static let recentsGap: CGFloat = 8
}

/// "38%" from a Plex progress string such as "38% • Direct Play". Falls back to the full text.
func leadingPercent(_ text: String) -> String {
    guard let range = text.range(of: #"^\d{1,3}%"#, options: .regularExpression) else { return text }
    return String(text[range])
}

/// "S39E4" from an episode subtitle such as "Show - S39E4". Other subtitles (movies) pass through.
func plexContext(_ subtitle: String?) -> String {
    let sub = subtitle ?? ""
    if let n = episodeNumbers(sub) { return episodeLabel(n) }
    return sub
}

/// Badge in the bottom-right corner of the art ("now", "3h", "5m").
struct SpecBadge: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.system(size: 10, weight: .semibold))
            .foregroundStyle(.white)
            .padding(.horizontal, 4)
            .frame(height: 12)
            .background(RoundedRectangle(cornerRadius: 4, style: .continuous).fill(Color.black.opacity(0.66)))
            .widgetAccentable()
    }
}

/// Art with a badge on its bottom-right corner.
struct SpecArt: View {
    let image: UIImage?
    let width: CGFloat
    let height: CGFloat
    let radius: CGFloat
    var badge: String? = nil

    var body: some View {
        VArt(image: image, width: width, height: height, radius: radius)
            .overlay(alignment: .bottomTrailing) {
                if let badge {
                    SpecBadge(text: badge).padding(3)
                }
            }
    }
}

/// Empty frame slot: a dashed outline, no text.
struct SpecEmptySlot: View {
    var body: some View {
        RoundedRectangle(cornerRadius: 10, style: .continuous)
            .strokeBorder(Color.white.opacity(0.2), style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
            .frame(width: SpecFrame.slotWidth, height: SpecFrame.slotHeight)
    }
}

/// Slot 4 when there are more than 4 active: "+N more", dashed outline.
struct SpecMoreSlot: View {
    let count: Int

    var body: some View {
        Text("+\(count) more")
            .font(.system(size: 11, weight: .semibold))
            .foregroundStyle(.white.opacity(0.8))
            .frame(width: SpecFrame.slotWidth, height: SpecFrame.slotHeight)
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(Color.white.opacity(0.2), style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
            )
    }
}

/// Active slot: art on the left, then title (2 lines), context (11 pt) and "user · pct%" (10 pt).
struct SpecSlot: View {
    let image: UIImage?
    let artWidth: CGFloat
    let title: String
    let context: String
    let meta: String

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            SpecArt(image: image, width: artWidth, height: SpecFrame.slotHeight, radius: 10, badge: "now")
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.system(size: 13, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                    .lineLimit(2)
                Text(context)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.white.opacity(0.8))
                    .lineLimit(1)
                Text(meta)
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(VPal.sub)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .topLeading)
        }
        .frame(width: SpecFrame.slotWidth, height: SpecFrame.slotHeight, alignment: .topLeading)
    }
}

/// Nothing playing: a 2×2 mosaic of art, 198 pt tall. Missing art shows a grey block.
func specMosaic(_ paths: [String?], width: CGFloat, images: [String: Data]) -> some View {
    let p: [String?] = (0..<4).map { $0 < paths.count ? paths[$0] : nil }
    return VStack(spacing: SpecFrame.gap) {
        HStack(spacing: SpecFrame.gap) {
            VArt(image: remoteImage(p[0], in: images), width: width, height: SpecFrame.slotHeight, radius: 10)
            VArt(image: remoteImage(p[1], in: images), width: width, height: SpecFrame.slotHeight, radius: 10)
        }
        HStack(spacing: SpecFrame.gap) {
            VArt(image: remoteImage(p[2], in: images), width: width, height: SpecFrame.slotHeight, radius: 10)
            VArt(image: remoteImage(p[3], in: images), width: width, height: SpecFrame.slotHeight, radius: 10)
        }
    }
    .frame(height: SpecFrame.height, alignment: .top)
}

// MARK: - ABS (active rows on hold; v12 recents and nothing-playing mosaic)

struct SpecABSView: View {
    let entry: FeedEntry

    private var reading: [ReadingItem] { entry.feed?.audiobooks?.reading ?? [] }
    private var recents: [RecentItem] { entry.feed?.audiobooks?.recent ?? [] }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            SpecHeader(icon: bundledImage("header-icon", "png"),
                       title: "Audiobookshelf",
                       trailing: reading.isEmpty ? "Nothing playing" : "\(reading.count) listening",
                       color: VPal.abs,
                       dimmed: entry.pulsing)
                .padding(.bottom, SpecMetrics.sectionGap)
            Group {
                if entry.feed == nil {
                    SpecNoData()
                } else {
                    VStack(alignment: .leading, spacing: SpecFrame.recentsGap) {
                        if reading.isEmpty {
                            specMosaic(recents.map { $0.coverPath }, width: 96, images: entry.images)
                                .frame(maxWidth: .infinity)
                        } else if reading.count == 1 {
                            heroCard(reading[0])
                        } else {
                            activeList
                        }
                        recentRow
                    }
                }
            }
            .frame(height: SpecMetrics.rowsHeight, alignment: .top)
            SpecFooter(date: entry.date)
        }
    }

    // One active listener: hero card, 136 pt cover. Approved spec; held until v13.
    private func heroCard(_ book: ReadingItem) -> some View {
        HStack(alignment: .top, spacing: 12) {
            VArt(image: remoteImage(book.coverPath, in: entry.images), width: 136, height: 136, radius: 14)
            VStack(alignment: .leading, spacing: 6) {
                Text(book.title)
                    .font(.system(size: 18, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                    .lineLimit(2)
                Text(vName(book.user))
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(VPal.sub)
                    .lineLimit(1)
                Spacer(minLength: 0)
                VBar(value: book.progress, tint: VPal.abs)
                HStack(spacing: 4) {
                    Text("\(SpecText.percent(book.progress)) ·")
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(VPal.sub)
                    if let ago = specAgoMs(book.lastUpdate) {
                        Text(ago)
                            .font(.system(size: 10, weight: .medium))
                            .foregroundStyle(VPal.abs)
                            .widgetAccentable()
                    }
                }
                .lineLimit(1)
            }
            .frame(width: 192, height: 136)
        }
        .frame(height: 136)
    }

    // Two or more active listeners: compact rows. Four or more: two rows and a "+N more" line.
    @ViewBuilder private var activeList: some View {
        if reading.count <= 3 {
            VStack(alignment: .leading, spacing: SpecMetrics.rowGap) {
                ForEach(Array(reading.enumerated()), id: \.offset) { _, book in
                    compactRow(book)
                }
            }
        } else {
            VStack(alignment: .leading, spacing: SpecMetrics.rowGap) {
                compactRow(reading[0])
                compactRow(reading[1])
                Text("+\(reading.count - 2) more listening")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(VPal.abs)
                    .widgetAccentable()
                    .frame(height: SpecMetrics.moreHeight, alignment: .leading)
            }
        }
    }

    private func compactRow(_ book: ReadingItem) -> some View {
        HStack(alignment: .top, spacing: 10) {
            VArt(image: remoteImage(book.coverPath, in: entry.images), width: 60, height: 60, radius: 10)
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text(book.title)
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                    Spacer(minLength: 4)
                    if let ago = specAgoMs(book.lastUpdate) {
                        Text(ago)
                            .font(.system(size: 10, weight: .medium))
                            .foregroundStyle(VPal.abs)
                            .widgetAccentable()
                    }
                }
                Text("\(vName(book.user)) · \(SpecText.percent(book.progress))")
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(VPal.sub)
                    .lineLimit(1)
                VBar(value: book.progress, tint: VPal.abs)
                    .padding(.top, 2)
            }
        }
        .frame(height: 68)
    }

    /// Four recents, 80 pt tiles: 64×64 cover, "user · pct%". 78 pt tall.
    private var recentRow: some View {
        HStack(alignment: .top, spacing: SpecFrame.gap) {
            ForEach(Array(recents.prefix(4).enumerated()), id: \.offset) { _, item in
                absRecentTile(item)
            }
        }
        .frame(height: 78, alignment: .top)
    }

    private func absRecentTile(_ item: RecentItem) -> some View {
        VStack(alignment: .center, spacing: 2) {
            SpecArt(image: remoteImage(item.coverPath, in: entry.images),
                    width: 64, height: 64, radius: 6,
                    badge: specAgoMs(item.updatedAt)?.replacingOccurrences(of: " ago", with: ""))
            Text("\(vName(item.user)) · \(SpecText.percent(item.progress))")
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(.white)
                .lineLimit(1)
                .frame(width: 80, height: 12)
        }
        .frame(width: 80)
    }
}

// MARK: - Plex (v12)

struct SpecPlexView: View {
    let entry: FeedEntry

    private var playing: [PlexItem] { entry.feed?.plex?.nowPlaying ?? [] }
    private var groups: [PlexGroup] { groupRecentPlex(entry.feed?.plex?.recent ?? []) }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            SpecHeader(icon: bundledImage("plex-logo", "webp"),
                       title: "Plex",
                       trailing: playing.isEmpty ? "Nothing playing" : "\(playing.count) watching",
                       color: VPal.plex,
                       dimmed: entry.pulsing)
                .padding(.bottom, SpecMetrics.sectionGap)
            Group {
                if entry.feed == nil {
                    SpecNoData()
                } else {
                    VStack(alignment: .leading, spacing: SpecFrame.recentsGap) {
                        if playing.isEmpty {
                            specMosaic(groups.map { $0.poster }, width: 64, images: entry.images)
                                .frame(maxWidth: .infinity)
                        } else {
                            activeFrame
                        }
                        recentRow
                    }
                }
            }
            .frame(height: SpecMetrics.rowsHeight, alignment: .top)
            SpecFooter(date: entry.date)
        }
    }

    /// 1–4 playing fill slots in order. 5+ show 3 people and "+N more" in slot 4.
    private var activeFrame: some View {
        let people = playing.count > 4 ? 3 : playing.count
        let more = playing.count - people
        return VStack(alignment: .leading, spacing: SpecFrame.gap) {
            HStack(spacing: SpecFrame.gap) {
                activeSlot(0, people, more)
                activeSlot(1, people, more)
            }
            HStack(spacing: SpecFrame.gap) {
                activeSlot(2, people, more)
                activeSlot(3, people, more)
            }
        }
        .frame(height: SpecFrame.height, alignment: .top)
    }

    @ViewBuilder private func activeSlot(_ i: Int, _ people: Int, _ more: Int) -> some View {
        if i < people {
            plexSlot(playing[i])
        } else if i == 3 && more > 0 {
            SpecMoreSlot(count: more)
        } else {
            SpecEmptySlot()
        }
    }

    private func plexSlot(_ item: PlexItem) -> some View {
        SpecSlot(image: remoteImage(item.posterPath, in: entry.images),
                 artWidth: 64,
                 title: item.title,
                 context: plexContext(item.subtitle),
                 meta: "\(vName(item.user ?? "")) · \(leadingPercent(item.progress ?? ""))")
    }

    /// Four recent tiles: 43×64 poster, show title, episode, user. 102 pt tall.
    private var recentRow: some View {
        HStack(alignment: .top, spacing: SpecFrame.gap) {
            ForEach(Array(groups.prefix(4))) { group in
                plexRecentTile(group)
            }
        }
        .frame(height: 102, alignment: .top)
    }

    private func plexRecentTile(_ group: PlexGroup) -> some View {
        VStack(alignment: .center, spacing: 2) {
            SpecArt(image: remoteImage(group.poster, in: entry.images),
                    width: 43, height: 64, radius: 6,
                    badge: group.ago?.replacingOccurrences(of: " ago", with: ""))
            Text(group.title)
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(.white)
                .lineLimit(1)
                .frame(width: 80, height: 12)
            Text(group.episodeText)
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(VPal.plex)
                .lineLimit(1)
                .frame(width: 80, height: 12)
            Text(group.user)
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(VPal.sub)
                .lineLimit(1)
                .frame(width: 80, height: 12)
        }
        .frame(width: 80)
    }
}

// MARK: - Widgets

struct ABSLayoutWidget: Widget {
    let kind = "ABSLayoutWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: FeedProvider()) { entry in
            SpecABSView(entry: entry)
                .padding(SpecMetrics.insets)
                .containerBackground(VPal.absBG, for: .widget)
        }
        .configurationDisplayName("Audiobookshelf")
        .description("Everyone listening now, and recent books.")
        .supportedFamilies([.systemLarge])
        .contentMarginsDisabled()
    }
}

struct PlexLayoutWidget: Widget {
    let kind = "PlexLayoutWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: FeedProvider()) { entry in
            SpecPlexView(entry: entry)
                .padding(SpecMetrics.insets)
                .containerBackground(VPal.plexBG, for: .widget)
        }
        .configurationDisplayName("Plex")
        .description("Everyone watching now, and recent watches.")
        .supportedFamilies([.systemLarge])
        .contentMarginsDisabled()
    }
}
