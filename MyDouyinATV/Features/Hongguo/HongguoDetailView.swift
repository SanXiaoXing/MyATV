import SwiftUI

struct HongguoDetailView: View {
    let show: HongguoSeries
    @EnvironmentObject private var library: LibraryStore
    @State private var playback: HongguoPlaybackRequest?
    @State private var choosingPreview = false

    var body: some View {
        let saved = library.hongguo.contains { $0.id == show.id }
        let episodes = show.episodes
        let record = library.recentHongguo.first { $0.id == show.id }
        ScrollView {
            HStack(alignment: .top, spacing: 74) {
                HongguoCover(show: show).frame(width: 440).clipShape(RoundedRectangle(cornerRadius: 26))
                VStack(alignment: .leading, spacing: 26) {
                    Text(show.title).font(.title.bold())
                    Text([show.episodeCount.map { "\($0) 集" }, show.scoreText, show.heatText]
                        .compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: "   ·   "))
                        .foregroundStyle(Platform.hongguo.tint)
                    Text((show.tags ?? []).joined(separator: "  ·  ")).font(.callout)
                    Button {
                        library.toggleHongguo(show)
                    } label: {
                        Label(saved ? "取消追剧" : "加入追剧", systemImage: saved ? "checkmark" : "plus")
                    }
                    if episodes.isEmpty {
                        Text("官网暂未提供可打开的公开集数。").foregroundStyle(.secondary)
                    } else {
                        if let record, let target = record.episode(in: show) {
                            Button("继续观看 · " + record.label) {
                                playback = .init(episode: target, seconds: record.seconds)
                            }
                        }
                        Text("公开选集").font(.headline)
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 195), spacing: 26)], spacing: 25) {
                            ForEach(episodes) { item in
                                Button("第 \(item.id) 集") {
                                    playback = .init(episode: item, seconds: record?.videoID == item.videoID ? record?.seconds ?? 0 : 0)
                                }
                            }
                        }
                        HStack {
                            Button("原生试看") { choosingPreview = true }
                            if record != nil {
                                Button("清除进度") { library.saveProgress(show, nil) }
                            }
                        }
                        Text("正片优先使用原生播放，不支持时保留官网播放器。试看不计入进度。")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                    if let synopsis = show.description, !synopsis.isEmpty {
                        Text(synopsis).font(.callout).lineSpacing(9)
                    }
                }.frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.vertical, 60)
        }
        .background {
            LinearGradient(colors: [.orange.opacity(0.18), .black], startPoint: .topLeading, endPoint: .center)
                .ignoresSafeArea()
        }
        .confirmationDialog("选择试看片段", isPresented: $choosingPreview) {
            ForEach(episodes) { item in
                Button("第 \(item.id) 集试看") { playback = .init(episode: item, preview: true) }
            }
        }
        .fullScreenCover(item: $playback) { request in
            HongguoPlayer(show: show, request: request)
        }
    }
}
