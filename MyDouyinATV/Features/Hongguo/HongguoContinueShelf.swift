import SwiftUI

struct HongguoContinueShelf: View {
    @EnvironmentObject private var library: LibraryStore
    @State private var playing: HongguoProgress?

    var body: some View {
        if !library.recentHongguo.isEmpty {
            VStack(alignment: .leading, spacing: 14) {
                Text("继续观看").font(.headline)
                ScrollView(.horizontal, showsIndicators: false) {
                    LazyHStack(spacing: 38) {
                        ForEach(library.recentHongguo) { record in
                            Button { playing = record } label: {
                                HStack(spacing: 20) {
                                    HongguoCover(show: record.show).frame(width: 106)
                                    VStack(alignment: .leading, spacing: 14) {
                                        Text(record.show.title).lineLimit(1).font(.headline)
                                        Text("红果 · " + record.label).font(.caption)
                                        ProgressView(value: record.seconds, total: max(1, record.duration))
                                            .tint(.orange)
                                    }
                                    .frame(width: 335, alignment: .leading)
                                }
                                .padding(18)
                                .background(.white.opacity(0.12))
                                .foregroundStyle(.white)
                            }
                            .buttonStyle(.card)
                        }
                    }.padding(.vertical, 20)
                }.scrollClipDisabled()
            }
            .focusSection()
            .fullScreenCover(item: $playing) { record in
                if let episode = record.episode {
                    HongguoPlayer(show: record.show, request: .init(episode: episode, seconds: record.seconds))
                }
            }
        }
    }
}
