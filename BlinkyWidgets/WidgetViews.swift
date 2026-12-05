import SwiftUI
import WidgetKit

struct AudiobookshelfView: View {
    @Environment(\.widgetFamily) private var family
    let entry: FeedEntry

    var body: some View {
        if let audio = entry.feed?.audiobooks {
            let reading = audio.reading ?? []
            let recent = audio.recent ?? []
            if family == .systemSmall {
                if let first = reading.first {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("READING").font(.caption2.bold()).foregroundStyle(.indigo)
                        Text(first.title).font(.headline).lineLimit(2)
                        Text(first.author ?? "").font(.caption).foregroundStyle(.secondary).lineLimit(1)
                        Spacer(minLength: 0)
                        ProgressView(value: first.progress).tint(.blue)
                        Text("\(Int(first.progress * 100))% · \(first.user)")
                            .font(.caption2).foregroundStyle(.secondary)
                    }
                } else {
                    EmptyState(text: "Nothing being read")
                }
            } else {
                HStack(alignment: .top, spacing: 12) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("READING").font(.caption2.bold()).foregroundStyle(.indigo)
                        if let first = reading.first {
                            Text(first.title).font(.subheadline.bold()).lineLimit(2)
                            ProgressView(value: first.progress).tint(.blue)
                            Text("\(Int(first.progress * 100))% · \(first.user)")
                                .font(.caption2).foregroundStyle(.secondary)
                        } else {
                            Text("Nothing being read").font(.caption).foregroundStyle(.secondary)
                        }
                    }
                    VStack(alignment: .leading, spacing: 4) {
                        Text("RECENT").font(.caption2.bold()).foregroundStyle(.indigo)
                        ForEach(Array(recent.prefix(3).enumerated()), id: \.offset) { _, item in
                            Text("\(item.title)").font(.caption).lineLimit(1)
                            Text("\(item.user) · \(Int(item.progress * 100))%")
                                .font(.caption2).foregroundStyle(.secondary)
                        }
                    }
                }
            }
        } else {
            EmptyState(text: "Offline")
        }
    }
}

struct PlexView: View {
    @Environment(\.widgetFamily) private var family
    let entry: FeedEntry

    var body: some View {
        if let plex = entry.feed?.plex {
            let playing = plex.nowPlaying ?? []
            let recent = plex.recent ?? []
            if family == .systemSmall {
                VStack(alignment: .leading, spacing: 4) {
                    Text("PLEX").font(.caption2.bold()).foregroundStyle(.orange)
                    if let first = playing.first {
                        Text(first.title).font(.headline).lineLimit(2)
                        Text(first.subtitle ?? "").font(.caption).foregroundStyle(.secondary).lineLimit(1)
                        Spacer(minLength: 0)
                        Text("\(playing.count) playing").font(.caption2).foregroundStyle(.secondary)
                    } else {
                        Text("Nothing playing").font(.subheadline)
                        Spacer(minLength: 0)
                        Text("\(recent.count) recent").font(.caption2).foregroundStyle(.secondary)
                    }
                }
            } else {
                HStack(alignment: .top, spacing: 12) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("NOW PLAYING").font(.caption2.bold()).foregroundStyle(.orange)
                        if let first = playing.first {
                            Text(first.title).font(.subheadline.bold()).lineLimit(2)
                            Text(first.user ?? "").font(.caption2).foregroundStyle(.secondary)
                        } else {
                            Text("Nothing playing").font(.caption).foregroundStyle(.secondary)
                        }
                    }
                    VStack(alignment: .leading, spacing: 4) {
                        Text("RECENT").font(.caption2.bold()).foregroundStyle(.orange)
                        ForEach(Array(recent.prefix(3).enumerated()), id: \.offset) { _, item in
                            Text(item.title).font(.caption).lineLimit(1)
                            Text(item.subtitle ?? "").font(.caption2).foregroundStyle(.secondary).lineLimit(1)
                        }
                    }
                }
            }
        } else {
            EmptyState(text: "Offline")
        }
    }
}

struct EmptyState: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.subheadline)
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }
}
