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

// MARK: - ABS

struct SpecABSView: View {
    let entry: FeedEntry

    private var reading: [ReadingItem] { entry.feed?.audiobooks?.reading ?? [] }
    private var recents: [RecentItem] { entry.feed?.audiobooks?.recent ?? [] }

    /// Active block height by count: 0 → 0, 1 → 136, 2 → 142, 3 → 216, 4+ → 162.
    private var activeHeight: CGFloat {
        switch reading.count {
        case 0: return 0
        case 1: return 136
        case 2: return 142
        case 3: return 216
        default: return 162
        }
    }

    /// 0 active: 5 rows at 44 pt. Otherwise the spec formula, 2 to 4 rows of 34 pt.
    private var recentCount: Int {
        if reading.isEmpty { return min(5, recents.count) }
        let remaining = SpecMetrics.rowsHeight - activeHeight - SpecMetrics.sectionGap
        return min(recents.count, SpecMetrics.recentCount(remaining: remaining, cap: 4, minimum: 2))
    }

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
                    VStack(alignment: .leading, spacing: SpecMetrics.sectionGap) {
                        if reading.count == 1 {
                            heroCard(reading[0])
                        } else if reading.count > 1 {
                            activeList
                        }
                        recentList
                    }
                }
            }
            .frame(height: SpecMetrics.rowsHeight, alignment: .top)
            SpecFooter(date: entry.date)
        }
    }

    // One active listener: hero card, 136 pt cover.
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

    @ViewBuilder private var recentList: some View {
        let shown = Array(recents.prefix(recentCount))
        let rowHeight: CGFloat = reading.isEmpty ? 44 : 34
        if !shown.isEmpty {
            VStack(alignment: .leading, spacing: SpecMetrics.rowGap) {
                ForEach(Array(shown.enumerated()), id: \.offset) { _, item in
                    recentRow(item, rowHeight: rowHeight)
                }
            }
        }
    }

    private func recentRow(_ item: RecentItem, rowHeight: CGFloat) -> some View {
        let art: CGFloat = rowHeight == 44 ? 40 : 30
        return HStack(spacing: 8) {
            VArt(image: remoteImage(item.coverPath, in: entry.images), width: art, height: art, radius: 6)
            VStack(alignment: .leading, spacing: 1) {
                Text(item.title)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                HStack(spacing: 4) {
                    Text("\(vName(item.user)) · \(SpecText.percent(item.progress))")
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(VPal.sub)
                        .lineLimit(1)
                    if let ago = specAgoMs(item.updatedAt) {
                        Text(ago)
                            .font(.system(size: 10, weight: .medium))
                            .foregroundStyle(VPal.abs)
                            .widgetAccentable()
                            .layoutPriority(1)
                    }
                }
            }
            Spacer(minLength: 0)
        }
        .frame(height: rowHeight)
    }
}

// MARK: - Plex

struct SpecPlexView: View {
    let entry: FeedEntry

    private var playing: [PlexItem] { entry.feed?.plex?.nowPlaying ?? [] }
    private var groups: [PlexGroup] { groupRecentPlex(entry.feed?.plex?.recent ?? []) }

    /// Playing block height by count: 0 → 0, 1–4 → rows, 5+ → 188 (3 rows and a "+N more" line).
    private var playingHeight: CGFloat {
        switch playing.count {
        case 0: return 0
        case 1...3: return CGFloat(playing.count) * 52 + CGFloat(playing.count - 1) * SpecMetrics.rowGap
        // Four playing: 2×2 grid of 64×96 posters, 96 + 6 + 96 = 198 pt (widget-design-review-v9 .ov2.plex).
        case 4: return 198
        default: return 188
        }
    }

    /// 0 playing: 5 rows at 44 pt. Otherwise the spec formula, with minimum 2 when 4 or fewer playing.
    private var recentCount: Int {
        if playing.isEmpty { return min(5, groups.count) }
        // Four playing: one row of four recent tiles (308 of 314 pt total).
        if playing.count == 4 { return min(4, groups.count) }
        let remaining = SpecMetrics.rowsHeight - playingHeight - SpecMetrics.sectionGap
        let minimum = playing.count <= 4 ? 2 : 0
        return min(groups.count, SpecMetrics.recentCount(remaining: remaining, cap: 5, minimum: minimum))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            SpecHeader(icon: bundledImage("plex-logo", "webp"),
                       title: "Plex",
                       trailing: playing.isEmpty ? "Nothing playing" : "\(playing.count) playing",
                       color: VPal.plex,
                       dimmed: entry.pulsing)
                .padding(.bottom, SpecMetrics.sectionGap)
            Group {
                if entry.feed == nil {
                    SpecNoData()
                } else {
                    VStack(alignment: .leading, spacing: SpecMetrics.sectionGap) {
                        if playing.count == 4 {
                            playingGrid
                        } else if !playing.isEmpty {
                            playingList
                        }
                        recentList
                    }
                }
            }
            .frame(height: SpecMetrics.rowsHeight, alignment: .top)
            SpecFooter(date: entry.date)
        }
    }

    @ViewBuilder private var playingList: some View {
        let shown = playing.count <= 4 ? playing : Array(playing.prefix(3))
        VStack(alignment: .leading, spacing: SpecMetrics.rowGap) {
            ForEach(Array(shown.enumerated()), id: \.offset) { _, item in
                playingRow(item)
            }
            if playing.count > 4 {
                Text("+\(playing.count - 3) more playing")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(VPal.plex)
                    .widgetAccentable()
                    .frame(height: SpecMetrics.moreHeight, alignment: .leading)
            }
        }
    }

    /// Four playing: 2×2 grid of 64×96 posters with a name band (top) and "now" badge (bottom right).
    private var playingGrid: some View {
        let p = Array(playing.prefix(4))
        return VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                posterTile(p[0])
                posterTile(p[1])
            }
            HStack(spacing: 6) {
                posterTile(p[2])
                posterTile(p[3])
            }
        }
        .frame(height: 198, alignment: .top)
    }

    private func posterTile(_ item: PlexItem) -> some View {
        ZStack {
            VArt(image: remoteImage(item.posterPath, in: entry.images), width: 64, height: 96, radius: 10)
            VStack(spacing: 0) {
                HStack(spacing: 0) {
                    Text(vName(item.user ?? ""))
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                        .padding(.horizontal, 4)
                        .frame(height: 12)
                        .background(RoundedRectangle(cornerRadius: 4).fill(Color.black.opacity(0.6)))
                    Spacer(minLength: 0)
                }
                Spacer(minLength: 0)
                HStack(spacing: 0) {
                    Spacer(minLength: 0)
                    Text("now")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 4)
                        .frame(height: 12)
                        .background(RoundedRectangle(cornerRadius: 4).fill(Color.black.opacity(0.66)))
                }
            }
            .padding(3)
        }
        .frame(width: 64, height: 96)
    }

    /// Four playing: one row of four 80 pt recent tiles with 43×64 posters (widget-design-review-v9 .rg.plex).
    /// 4 × 80 + 3 × 6 = 338 pt wide, 102 pt tall.
    private var tileRow: some View {
        HStack(alignment: .top, spacing: 6) {
            ForEach(Array(groups.prefix(4))) { group in
                recentTile(group)
            }
        }
        .frame(height: 102, alignment: .top)
    }

    private func recentTile(_ group: PlexGroup) -> some View {
        VStack(alignment: .center, spacing: 2) {
            ZStack(alignment: .bottomTrailing) {
                VArt(image: remoteImage(group.poster, in: entry.images), width: 43, height: 64, radius: 6)
                if let ago = group.ago {
                    Text(ago.replacingOccurrences(of: " ago", with: ""))
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 3)
                        .frame(height: 12)
                        .background(RoundedRectangle(cornerRadius: 4).fill(Color.black.opacity(0.66)))
                        .widgetAccentable()
                        .offset(x: 2, y: -2)
                }
            }
            .frame(width: 43, height: 64)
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

    private func playingRow(_ item: PlexItem) -> some View {
        let meta = [item.user.map(vName), item.subtitle]
            .compactMap { $0 }
            .filter { !$0.isEmpty }
            .joined(separator: " · ")
        return HStack(alignment: .top, spacing: 10) {
            VArt(image: remoteImage(item.posterPath, in: entry.images), width: 36, height: 52, radius: 6)
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(item.title)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                    Spacer(minLength: 4)
                    Text(item.progress ?? "")
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(VPal.plex)
                        .widgetAccentable()
                        .frame(width: 44, alignment: .trailing)
                }
                Text(meta)
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(VPal.sub)
                    .lineLimit(1)
            }
        }
        .frame(height: 52)
    }

    @ViewBuilder private var recentList: some View {
        if playing.count == 4 {
            tileRow
        } else {
            listRows
        }
    }

    @ViewBuilder private var listRows: some View {
        let shown = Array(groups.prefix(recentCount))
        let rowHeight: CGFloat = playing.isEmpty ? 44 : 34
        if !shown.isEmpty {
            VStack(alignment: .leading, spacing: SpecMetrics.rowGap) {
                ForEach(shown) { group in
                    recentRow(group, rowHeight: rowHeight)
                }
            }
        }
    }

    private func recentRow(_ group: PlexGroup, rowHeight: CGFloat) -> some View {
        let width: CGFloat = rowHeight == 44 ? 30 : 24
        return HStack(spacing: 8) {
            VArt(image: remoteImage(group.poster, in: entry.images), width: width, height: rowHeight, radius: 4)
            VStack(alignment: .leading, spacing: 1) {
                Text(group.title)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                HStack(spacing: 4) {
                    Text(group.base)
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(VPal.sub)
                        .lineLimit(1)
                    if let ago = group.ago {
                        Text(ago)
                            .font(.system(size: 10, weight: .medium))
                            .foregroundStyle(VPal.plex)
                            .widgetAccentable()
                            .layoutPriority(1)
                    }
                }
            }
            Spacer(minLength: 0)
        }
        .frame(height: rowHeight)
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
