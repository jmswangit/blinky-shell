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
func specMosaic(_ paths: [String?], width: CGFloat, height: CGFloat, radius: CGFloat, images: [String: Data]) -> some View {
    let p: [String?] = (0..<4).map { $0 < paths.count ? paths[$0] : nil }
    return VStack(spacing: SpecFrame.gap) {
        HStack(spacing: SpecFrame.gap) {
            VArt(image: remoteImage(p[0], in: images), width: width, height: height, radius: radius)
            VArt(image: remoteImage(p[1], in: images), width: width, height: height, radius: radius)
        }
        HStack(spacing: SpecFrame.gap) {
            VArt(image: remoteImage(p[2], in: images), width: width, height: height, radius: radius)
            VArt(image: remoteImage(p[3], in: images), width: width, height: height, radius: radius)
        }
    }
    .frame(height: height * 2 + SpecFrame.gap, alignment: .top)
}

// MARK: - ABS (option B from v13)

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
                            // Nothing playing: 80×80 covers in the mosaic and in the recents row. 166 + 8 + 95 = 269 pt.
                            specMosaic(recents.prefix(4).map { $0.coverPath }, width: 80, height: 80, radius: 10, images: entry.images)
                                .frame(maxWidth: .infinity)
                            nothingRecentRow
                        } else {
                            coverGrid
                            recentRows
                        }
                    }
                }
            }
            .frame(height: SpecMetrics.rowsHeight, alignment: .top)
            SpecFooter(date: entry.date)
        }
    }

    /// Option B: fixed 96 pt covers, 3 per row, wrapping to a second row. Caption is "user · pct%" under each cover.
    /// One row is 111 pt (96 + 3 + 12); two rows are 228 pt (2 × 111 + 6). Shows at most 6.
    private var coverGrid: some View {
        let shown = Array(reading.prefix(6))
        let rows = stride(from: 0, to: shown.count, by: 3).map { Array(shown[$0..<min($0 + 3, shown.count)]) }
        let blockHeight: CGFloat = rows.count > 1 ? 228 : 111
        return VStack(alignment: .leading, spacing: SpecFrame.gap) {
            ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                HStack(alignment: .top, spacing: SpecFrame.gap) {
                    ForEach(Array(row.enumerated()), id: \.offset) { _, book in
                        absCover(book)
                    }
                }
            }
        }
        .frame(height: blockHeight, alignment: .top)
    }

    private func absCover(_ book: ReadingItem) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            SpecArt(image: remoteImage(book.coverPath, in: entry.images),
                    width: 96, height: 96, radius: 10, badge: "now")
            Text("\(vName(book.user)) · \(SpecText.percent(book.progress))")
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(VPal.sub)
                .lineLimit(1)
                .frame(width: 96, height: 12, alignment: .leading)
        }
        .frame(width: 96)
    }

    /// Recents: 2 rows of 4 tiles when fewer than 4 are active (1 to 3); otherwise 1 row.
    /// With nothing playing, the mosaic takes the space, so it stays at 1 row.
    private var recentRows: some View {
        let perRow = 4
        // Only used with 1 or more active: 2 rows for 1–3, 1 row for 4+.
        let rowCount = (1...3).contains(reading.count) ? 2 : 1
        let shown = Array(recents.prefix(perRow * rowCount))
        let rows = stride(from: 0, to: shown.count, by: perRow).map { Array(shown[$0..<min($0 + perRow, shown.count)]) }
        return VStack(alignment: .leading, spacing: SpecFrame.gap) {
            ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                HStack(alignment: .top, spacing: SpecFrame.gap) {
                    ForEach(Array(row.enumerated()), id: \.offset) { _, item in
                        absRecentTile(item)
                    }
                }
                .frame(height: 78, alignment: .top)
            }
        }
    }

    /// 80 pt tile: 64×64 cover, "user · pct%". 78 pt tall.
    /// Nothing playing: four recents after the mosaic's four, 80×80 covers, caption under each. 95 pt tall.
    /// The live feed has 7 ABS recents, so this row shows 3 tiles until there are 8.
    private var nothingRecentRow: some View {
        HStack(alignment: .top, spacing: SpecFrame.gap) {
            ForEach(Array(recents.dropFirst(4).prefix(4).enumerated()), id: \.offset) { _, item in
                absNothingTile(item)
            }
        }
        .frame(height: 95, alignment: .top)
    }

    private func absNothingTile(_ item: RecentItem) -> some View {
        VStack(alignment: .center, spacing: 0) {
            SpecArt(image: remoteImage(item.coverPath, in: entry.images),
                    width: 80, height: 80, radius: 10,
                    badge: specAgoMs(item.updatedAt)?.replacingOccurrences(of: " ago", with: ""))
            Text("\(vName(item.user)) · \(SpecText.percent(item.progress))")
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(.white)
                .lineLimit(1)
                .frame(width: 80, height: 12)
                .padding(.top, 3)
        }
        .frame(width: 80)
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
                            // Nothing playing: 58×87 (2:3) posters in the mosaic and in the recents row. 180 + 8 + 125 = 313 pt.
                            specMosaic(groups.prefix(4).map { $0.poster }, width: 58, height: 87, radius: 6, images: entry.images)
                                .frame(maxWidth: .infinity)
                            nothingRecentRow
                        } else {
                            activeFrame
                            recentRow
                        }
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

    /// Nothing playing: four recents after the mosaic's four, 58×87 posters (2:3). 125 pt tall.
    private var nothingRecentRow: some View {
        HStack(alignment: .top, spacing: SpecFrame.gap) {
            ForEach(Array(groups.dropFirst(4).prefix(4))) { group in
                plexNothingTile(group)
            }
        }
        .frame(height: 125, alignment: .top)
    }

    private func plexNothingTile(_ group: PlexGroup) -> some View {
        VStack(alignment: .center, spacing: 0) {
            SpecArt(image: remoteImage(group.poster, in: entry.images),
                    width: 58, height: 87, radius: 6,
                    badge: group.ago?.replacingOccurrences(of: " ago", with: ""))
            Text(group.title)
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(.white)
                .lineLimit(1)
                .frame(width: 80, height: 12)
                .padding(.top, 2)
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
