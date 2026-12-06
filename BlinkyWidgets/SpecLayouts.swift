import SwiftUI
import UIKit
import WidgetKit

// Layout spec v16c (widget-spec-v16c.md): one ABS widget and one Plex widget, systemLarge.
// Canvas 364x382. Content box 316 wide after 24 pt side, 30 pt top, 30 pt bottom insets (v16f).
// Vertical: top 30, header 20, gap 2, rows 282, gap 4, footer 14, bottom 30 = 382.

enum SpecMetrics {
    static let insets = EdgeInsets(top: 30, leading: 24, bottom: 30, trailing: 24)
    static let rowsHeight: CGFloat = 282
    static let rowGap: CGFloat = 6
    static let sectionGap: CGFloat = 2
    static let headerHeight: CGFloat = 20
    static let footerGap: CGFloat = 4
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
        formatter.dateFormat = "h:mm a"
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
                .animation(.easeInOut(duration: 1.6), value: dimmed)
                .frame(width: 20, height: 20)
                .background(Circle().fill(Color.white.opacity(0.1)))
                // 96 pt tap target centred on the 20 pt icon; the negative padding keeps the 20 pt layout footprint.
                .padding(38)
                .contentShape(Rectangle())
                .padding(-38)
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
        // v16d header margins: 6 pt off the logo's left edge and the refresh button's right edge.
        .padding(.horizontal, 6)
    }
}

/// "Updated h:mm a" footer, 14 pt tall, 4 pt below the rows.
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

// MARK: - Shared v15

enum SpecFrame {
    static let gap: CGFloat = 6
    static let recentsGap: CGFloat = 8
}

/// Splits a list into rows of `size`.
func specChunks<T>(_ items: [T], _ size: Int) -> [[T]] {
    stride(from: 0, to: items.count, by: size).map { Array(items[$0..<min($0 + size, items.count)]) }
}

/// "38%" from a Plex progress string such as "38% • Direct Play". Falls back to the full text.
func leadingPercent(_ text: String) -> String {
    guard let range = text.range(of: #"^\d{1,3}%"#, options: .regularExpression) else { return text }
    return String(text[range])
}

/// Plex state icon beside the percentage: play triangle for Direct Play, CPU for Transcode.
/// Bootstrap glyphs (react-icons 5.3.0), white. Assets are 42 px (14 pt at 3x); drawn at 7 pt. Progress text carries "• Direct Play" or "• Transcoding".
func plexStateIcon(_ progress: String?) -> UIImage? {
    guard let progress else { return nil }
    if progress.contains("Transcod") { return bundledImage("plex-state-transcode", "png") }
    if progress.contains("Direct Play") { return bundledImage("plex-state-direct-play", "png") }
    return nil
}

/// "S39E4" from an episode subtitle such as "Show - S39E4". Other subtitles (movies) pass through.
func plexContext(_ subtitle: String?) -> String {
    let sub = subtitle ?? ""
    if let n = episodeNumbers(sub) { return episodeLabel(n) }
    return sub
}

/// Alphabetical by name, as the v14 active order.
func byName(_ a: String, _ b: String) -> Bool {
    vName(a).localizedStandardCompare(vName(b)) == .orderedAscending
}

/// Active badge (v16b): "now" when the last activity is under 3 minutes ago, else "Nm".
/// Takes epoch milliseconds. Nil when there is no time, so no badge is drawn.
func specActiveBadge(_ ms: Double?) -> String? {
    guard let ms, ms > 0 else { return nil }
    let mins = Int((Date().timeIntervalSince1970 * 1000 - ms) / 60_000)
    if mins < 3 { return "now" }
    if mins < 60 { return "\(mins)m" }
    return "\(mins / 60)h"
}

/// Badge in the bottom-right corner of the art ("now", "3h", "5m", "just now").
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

// MARK: - ABS (v15)

/// "user · pct%" caption. The percentage is never cut: the user name shrinks (then truncates
/// only if it still doesn't fit), and the percentage keeps its full width.
struct SpecUserPercent: View {
    let user: String
    let percent: String
    let width: CGFloat
    var weight: Font.Weight = .medium
    var color: Color = VPal.sub
    var alignment: Alignment = .leading

    var body: some View {
        HStack(spacing: 0) {
            Text(vName(user))
                .lineLimit(1)
                .minimumScaleFactor(0.5)
            Text(" · \(percent)")
                .lineLimit(1)
                .fixedSize()
        }
        .font(.system(size: 10, weight: weight))
        .foregroundStyle(color)
        .frame(width: width, height: 12, alignment: alignment)
    }
}

struct SpecABSView: View {
    let entry: FeedEntry

    /// Active listeners, alphabetical by name.
    private var reading: [ReadingItem] {
        (entry.feed?.audiobooks?.reading ?? []).sorted { byName($0.user, $1.user) }
    }

    /// Recents, newest first.
    private var recents: [RecentItem] {
        (entry.feed?.audiobooks?.recent ?? []).sorted { ($0.updatedAt ?? 0) > ($1.updatedAt ?? 0) }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            SpecHeader(icon: bundledImage("header-icon", "png"),
                       title: "Audiobookshelf",
                       trailing: "\(reading.count) listening",
                       color: VPal.abs,
                       dimmed: entry.pulsing)
                .padding(.bottom, SpecMetrics.sectionGap)
            Group {
                if entry.feed == nil {
                    SpecNoData()
                } else {
                    VStack(alignment: .leading, spacing: SpecFrame.recentsGap) {
                        if reading.isEmpty {
                            nothingGrid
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

    // MARK: Nothing playing (v15): no mosaic. Every recent cover 80×80, rows of 3, newest first.

    /// v16c: 76 covers, tile 90. Max 9 covers (3 rows). Height: rows × 90 + (rows − 1) × 6. With 7 recents: 282.
    private var nothingGrid: some View {
        let rows = specChunks(Array(recents.prefix(9)), 3)
        let height = CGFloat(rows.count) * 88 + CGFloat(max(0, rows.count - 1)) * 4
        return VStack(alignment: .leading, spacing: 4) {
            ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                HStack(alignment: .top, spacing: SpecFrame.gap) {
                    ForEach(Array(row.enumerated()), id: \.offset) { _, item in
                        absNothingTile(item)
                    }
                }
            }
        }
        .frame(height: height, alignment: .top)
    }

    /// 76×76 cover (v16c), radius 6, time badge, caption "user · pct%" 2 pt below. 90 pt tall.
    private func absNothingTile(_ item: RecentItem) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            SpecArt(image: remoteImage(item.coverPath, in: entry.images),
                    width: 74, height: 74, radius: 6,
                    badge: specAgoMs(item.updatedAt)?.replacingOccurrences(of: " ago", with: ""))
            SpecUserPercent(user: item.user, percent: SpecText.percent(item.progress), width: 74)
                .padding(.top, 2)
        }
        .frame(width: 74)
    }

    // MARK: Active (option B, unchanged)

    /// 80 pt covers (v16c), 3 per row, wrapping to a second row. One row is 95 pt; two rows are 196 pt. At most 6.
    private var coverGrid: some View {
        let rows = specChunks(Array(reading.prefix(6)), 3)
        // v16d: 96 pt covers for 1–3 listeners, 76 pt for 4–6.
        let side: CGFloat = reading.count <= 3 ? 96 : 74
        let blockHeight: CGFloat = rows.count > 1 ? 2 * (side + 15) + 6 : side + 15
        return VStack(alignment: .leading, spacing: SpecFrame.gap) {
            ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                HStack(alignment: .top, spacing: SpecFrame.gap) {
                    ForEach(Array(row.enumerated()), id: \.offset) { _, book in
                        absCover(book, side: side)
                    }
                }
            }
        }
        .frame(height: blockHeight, alignment: .top)
    }

    private func absCover(_ book: ReadingItem, side: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            SpecArt(image: remoteImage(book.coverPath, in: entry.images),
                    width: side, height: side, radius: 10, badge: specActiveBadge(book.lastUpdate))
            SpecUserPercent(user: book.user, percent: SpecText.percent(book.progress), width: side)
        }
        .frame(width: side)
    }

    /// Recents with active listeners: 2 rows of 4 when fewer than 4 are active, otherwise 1 row.
    private var recentRows: some View {
        let rowCount = (1...3).contains(reading.count) ? 2 : 1
        let rows = specChunks(Array(recents.prefix(4 * rowCount)), 4)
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

    /// 78 pt tile (v16b): 64×64 cover, "user · pct%". 78 pt tall.
    private func absRecentTile(_ item: RecentItem) -> some View {
        VStack(alignment: .center, spacing: 2) {
            SpecArt(image: remoteImage(item.coverPath, in: entry.images),
                    width: 64, height: 64, radius: 6,
                    badge: specAgoMs(item.updatedAt)?.replacingOccurrences(of: " ago", with: ""))
            SpecUserPercent(user: item.user, percent: SpecText.percent(item.progress), width: 74,
                            weight: .semibold, color: .white, alignment: .center)
        }
        .frame(width: 74)
    }
}

// MARK: - Plex (v14 active, v15 nothing playing)

struct SpecPlexView: View {
    let entry: FeedEntry

    /// Active viewers, alphabetical by name. Paused viewers are included (live sessions).
    private var playing: [PlexItem] {
        (entry.feed?.plex?.nowPlaying ?? []).sorted { byName($0.user ?? "", $1.user ?? "") }
    }

    /// Recent groups, in the order the feed returns them (newest first).
    private var groups: [PlexGroup] { groupRecentPlex(entry.feed?.plex?.recent ?? []) }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            SpecHeader(icon: bundledImage("plex-logo", "webp"),
                       title: "Plex",
                       trailing: "\(playing.count) watching",
                       color: VPal.plex,
                       dimmed: entry.pulsing)
                .padding(.bottom, SpecMetrics.sectionGap)
            Group {
                if entry.feed == nil {
                    SpecNoData()
                } else {
                    VStack(alignment: .leading, spacing: SpecFrame.recentsGap) {
                        if playing.isEmpty {
                            nothingGrid
                        } else {
                            activeGrid
                            recentRow
                        }
                    }
                }
            }
            .frame(height: SpecMetrics.rowsHeight, alignment: .top)
            SpecFooter(date: entry.date)
        }
    }

    // MARK: Active (v14): grid chosen by count, captions under each poster, all viewers shown.

    /// v16d: at most 6 viewers, one row. Poster size by shown count; 6 or more uses 50×75.
    private func plexGrid(_ count: Int) -> (cols: Int, w: CGFloat, h: CGFloat) {
        switch count {
        case 0, 1, 2, 3: return (max(count, 1), 92, 138)
        case 4: return (4, 74, 111)
        case 5: return (5, 58, 87)
        default: return (6, 47, 70)
        }
    }

    /// v16g: one caption line under each poster (3 pt gap, 12 pt line). Viewers beyond 6 add a
    /// "+N more" line (14 pt) under the row.
    private var activeGrid: some View {
        let more = max(0, playing.count - 6)
        let g = plexGrid(min(playing.count, 6))
        let shown = Array(playing.prefix(6))
        // Poster, name line (3 + 12) and episode line (3 + 12).
        let blockHeight: CGFloat = g.h + 30 + (more > 0 ? 18 : 0)
        return VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top, spacing: SpecFrame.gap) {
                ForEach(Array(shown.enumerated()), id: \.offset) { _, item in
                    plexActiveCell(item, w: g.w, h: g.h)
                }
            }
            if more > 0 {
                Text("+\(more) more")
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(VPal.sub)
                    .lineLimit(1)
                    .frame(height: 12, alignment: .leading)
                    .padding(.top, 6)
            }
        }
        .frame(height: blockHeight, alignment: .top)
    }

    /// Active card (v16g): poster with the percent as a badge (bottom-right, like the time badge),
    /// then "name • [icon]" under it, then the season and episode ("S1E2") under that.
    /// The name shrinks; nothing else truncates.
    private func plexActiveCell(_ item: PlexItem, w: CGFloat, h: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            SpecArt(image: remoteImage(item.posterPath, in: entry.images),
                    width: w, height: h, radius: 10,
                    badge: leadingPercent(item.progress ?? ""))
            HStack(spacing: 0) {
                Text(vName(item.user ?? ""))
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(VPal.sub)
                    .lineLimit(1)
                    .truncationMode(.tail)
                if let icon = plexStateIcon(item.progress) {
                    Text(" •")
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(VPal.sub)
                        .fixedSize()
                        .layoutPriority(1)
                    Image(uiImage: icon)
                        .renderingMode(.template)
                        .resizable()
                        .frame(width: 11, height: 11)
                        .foregroundStyle(.white)
                        .padding(.leading, 4)
                        .layoutPriority(1)
                }
            }
            .frame(width: w, height: 12, alignment: .center)
            // nowPlaying has no season or episode fields, so the number comes from the subtitle
            // ("Show - S1E2"). Movies have none, so the line is blank and the cards stay the same height.
            Text(activeEpisodeLine(item.subtitle))
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(VPal.plex)
                .lineLimit(1)
                .frame(width: w, height: 12, alignment: .center)
        }
        .frame(width: w)
    }

    /// "S1E2" from an episode subtitle; "" for movies or no subtitle.
    private func activeEpisodeLine(_ subtitle: String?) -> String {
        guard let n = episodeNumbers(subtitle ?? "") else { return "" }
        return episodeLabel(n)
    }

    /// Four recents in one row (v16b): 78 pt tiles, 43×64 posters, three caption lines. 102 pt tall.
    private var recentRow: some View {
        HStack(alignment: .top, spacing: SpecFrame.gap) {
            ForEach(Array(groups.prefix(4))) { group in
                plexRecentTile(group)
            }
        }
        .frame(height: 102, alignment: .top)
    }

    /// Recents: no titles. Poster 43×64, episode line (9 pt, up to two lines), user. 74 pt wide, 102 pt tall.
    private func plexRecentTile(_ group: PlexGroup) -> some View {
        VStack(alignment: .center, spacing: 2) {
            SpecArt(image: remoteImage(group.poster, in: entry.images),
                    width: 43, height: 64, radius: 6,
                    badge: group.ago?.replacingOccurrences(of: " ago", with: ""))
            // Sized to its content (1 or 2 lines) so the user name sits right under it.
            // Movies have no episode text; the feed carries no release year, so the line is omitted.
            if !group.episodeText.isEmpty {
                Text(group.episodeText)
                    .font(.system(size: 9, weight: .medium))
                    .foregroundStyle(VPal.plex)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(width: 74)
            }
            Text(group.user)
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(VPal.sub)
                .lineLimit(1)
                .frame(width: 74, height: 12)
        }
        .frame(width: 74)
    }

    // MARK: Nothing playing (v15): no mosaic. Every recent poster 58×87, rows of 3, newest first.

    /// v16c nothing-playing: 4 across, 64×96 posters, gap 10, 8 shown in 2 rows.
    /// Each tile is 105 + 2 + 36 = 143 pt; two rows with an 8 pt gap = 294 of 296 pt. Row width 310.
    private var nothingGrid: some View {
        let rows = specChunks(Array(groups.prefix(8)), 4)
        let rowGap: CGFloat = 4
        let tileHeight: CGFloat = 96 + 2 + 36
        let height = CGFloat(rows.count) * tileHeight + CGFloat(max(0, rows.count - 1)) * rowGap
        return VStack(alignment: .leading, spacing: rowGap) {
            ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                HStack(alignment: .top, spacing: 10) {
                    ForEach(row) { group in
                        plexNothingTile(group)
                    }
                }
            }
        }
        .frame(height: height, alignment: .top)
    }

    /// 64×96 (2:3) poster, radius 6, time badge, three caption lines 2 pt below
    /// (title 10 pt bold, episode 9 pt, user 10 pt; 12 pt lines = 36 pt block).
    private func plexNothingTile(_ group: PlexGroup) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            SpecArt(image: remoteImage(group.poster, in: entry.images),
                    width: 64, height: 96, radius: 6,
                    badge: group.ago?.replacingOccurrences(of: " ago", with: ""))
            Text(group.title)
                .font(.system(size: 10, weight: .bold))
                .foregroundStyle(.white)
                .lineLimit(1)
                .frame(width: 64, height: 12, alignment: .leading)
                .padding(.top, 2)
            Text(group.episodeText)
                .font(.system(size: 9, weight: .medium))
                .foregroundStyle(VPal.plex)
                .lineLimit(1)
                .frame(width: 64, height: 12, alignment: .leading)
            Text(group.user)
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(VPal.sub)
                .lineLimit(1)
                .frame(width: 64, height: 12, alignment: .leading)
        }
        .frame(width: 64)
    }
}

// MARK: - Widgets

/// homepage://page?url=<percent-encoded page URL>. Homepage opens the page in an in-app web view.
func specPageURL(_ page: String) -> URL? {
    let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "-._~"))
    guard let encoded = page.addingPercentEncoding(withAllowedCharacters: allowed) else { return nil }
    return URL(string: "homepage://page?url=\(encoded)")
}

struct ABSLayoutWidget: Widget {
    let kind = "ABSLayoutWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: FeedProvider(kind: kind)) { entry in
            // Tap opens the Audiobookshelf page inside Homepage.
            Group {
                if let url = specPageURL("http://blinky-ubuntu:13378/") {
                    Link(destination: url) { SpecABSView(entry: entry).padding(SpecMetrics.insets) }
                } else {
                    SpecABSView(entry: entry).padding(SpecMetrics.insets)
                }
            }
            .refreshDimming()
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
        StaticConfiguration(kind: kind, provider: FeedProvider(kind: kind)) { entry in
            // Tap opens the Plex page inside Homepage.
            Group {
                if let url = specPageURL("http://blinky-ubuntu:32400/") {
                    Link(destination: url) { SpecPlexView(entry: entry).padding(SpecMetrics.insets) }
                } else {
                    SpecPlexView(entry: entry).padding(SpecMetrics.insets)
                }
            }
            .refreshDimming()
            .containerBackground(VPal.plexBG, for: .widget)
        }
        .configurationDisplayName("Plex")
        .description("Everyone watching now, and recent watches.")
        .supportedFamilies([.systemLarge])
        .contentMarginsDisabled()
    }
}
