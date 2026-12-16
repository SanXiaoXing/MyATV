import SwiftUI

struct VODGrid: View {
    let items: [VODTitle]
    var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 260), spacing: 40)], spacing: 42) {
            ForEach(items) { VODCard(item: $0) }
        }.padding(.vertical, 24)
    }
}

struct VODShelf: View {
    let items: [VODTitle]
    var resume = false

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            LazyHStack(spacing: 42) {
                ForEach(items) { item in VODCard(item: item, resume: resume).frame(width: 280) }
            }.padding(.vertical, 24)
        }.scrollClipDisabled().focusSection()
    }
}

struct VODCover: View {
    let item: VODTitle
    var body: some View {
        Color.gray.opacity(0.23)
            .aspectRatio(0.74, contentMode: .fit)
            .overlay {
                AsyncImage(url: item.cover) { phase in
                    if let image = phase.image { image.resizable().scaledToFill() }
                    else { Image(systemName: "film").font(.largeTitle) }
                }
            }.clipped()
    }
}

private struct VODCard: View {
    let item: VODTitle
    var resume = false
    @EnvironmentObject private var vod: VODStore

    var body: some View {
        NavigationLink {
            VODDetailView(item: item, autoResume: resume)
        } label: {
            VODCover(item: item)
                .overlay(alignment: .bottomLeading) {
                    LinearGradient(colors: [.clear, .black.opacity(0.96)], startPoint: .center, endPoint: .bottom)
                    VStack(alignment: .leading, spacing: 8) {
                        Text(item.title).font(.system(size: 28, weight: .semibold)).lineLimit(2)
                        if let record = vod.recent.first(where: { $0.id == item.id }) {
                            Text(record.episodeName + " · " + record.clock).font(.caption).lineLimit(1)
                        } else if !item.note.isEmpty { Text(item.note).font(.caption).lineLimit(1) }
                    }.padding(16).foregroundStyle(.white)
                }
        }.buttonStyle(.card)
    }
}

extension VODRecord {
    var clock: String { String(format: "%02d:%02d", Int(seconds) / 60, Int(seconds) % 60) }
}
