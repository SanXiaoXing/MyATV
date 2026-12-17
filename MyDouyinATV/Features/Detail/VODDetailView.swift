import SwiftUI

struct VODStart: Identifiable {
    let id = UUID()
    let line: VODLine
    let episode: VODEpisode
    let seconds: Double
}

struct VODDetailView: View {
    let item: VODTitle
    var autoResume = false
    @EnvironmentObject private var vod: VODStore
    @EnvironmentObject private var box: BoxStore
    @State private var detail: VODDetail?
    @State private var error: String?
    @State private var revision = UUID()
    @State private var route = 0
    @State private var playing: VODStart?
    @State private var web = false
    @State private var resumed = false

    var body: some View {
        let saved = vod.saved.contains { $0.id == item.id }
        let record = vod.recent.first { $0.id == item.id }
        ScrollView {
            HStack(alignment: .top, spacing: 60) {
                VODCover(item: item).frame(width: 400).clipShape(RoundedRectangle(cornerRadius: 25))
                VStack(alignment: .leading, spacing: 34) {
                    Text(item.title).font(.title.bold())
                    Text(item.isRenren ? "人人视频" : box.site(item.site)?.name ?? "TVBox")
                        .foregroundStyle(.secondary)
                    HStack {
                        Button(saved ? "取消追剧" : "加入追剧") { vod.toggle(item) }
                        if item.isRenren { Button("官网播放") { web = true } }
                    }
                    if let detail {
                        if let record, let (line, episode) = record.locate(in: detail), route == line.id {
                            Button("续播 · \(episode.name) · \(record.clock)") {
                                playing = VODStart(line: line, episode: episode, seconds: record.seconds)
                            }
                        }
                        if detail.lines.count > 1 {
                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 30) {
                                    ForEach(detail.lines) { line in
                                        let name = line.name.isEmpty ? "线路 \(line.id + 1)" : line.name
                                        Button((route == line.id ? "✓ " : "") + name) { route = line.id }
                                    }
                                }.padding(.vertical, 20)
                            }.scrollClipDisabled()
                        }
                        if let line = detail.lines.first(where: { $0.id == route }) {
                            LazyVGrid(columns: [GridItem(.adaptive(minimum: 200), spacing: 26)], spacing: 26) {
                                ForEach(line.episodes) { episode in
                                    Button(episode.name) {
                                        let same = record?.lineID == line.id && record?.line == line.name
                                            && record?.index == episode.id && record?.episodeName == episode.name
                                        playing = VODStart(line: line, episode: episode, seconds: same ? record?.seconds ?? 0 : 0)
                                    }
                                }
                            }
                        }
                        Text(detail.summary).font(.callout)
                    } else if let error {
                        Text(error)
                        Button("重试") { self.error = nil; revision = UUID() }
                    } else {
                        ProgressView("获取分集")
                    }
                }.frame(maxWidth: .infinity, alignment: .leading)
            }.padding(.vertical, 58)
        }
        .background {
            if item.isRenren && detail == nil && error == nil, let url = RenrenCatalog.page(item) {
                RenrenReader(url: url, script: RenrenCatalog.detail) { raw in
                    guard let info = RenrenCatalog.parseDetail(raw) else { return false }
                    accept(info)
                    return true
                } failure: { error = $0 }
                .id(revision)
            }
        }
        .task(id: revision) {
            guard detail == nil, !item.isRenren else { return }
            guard let site = box.site(item.site) else { error = "订阅已移除，请重新选择站点。"; return }
            do { accept(try await TVBoxClient.detail(site, item: item)) }
            catch where !Task.isCancelled { self.error = error.localizedDescription }
            catch {}
        }
        .fullScreenCover(item: $playing) { start in VODPlayer(item: item, start: start) }
        .fullScreenCover(isPresented: $web) {
            if let url = RenrenCatalog.page(item) { SiteBrowser(page: .renren(url)) }
        }
    }

    private func accept(_ info: VODDetail) {
        detail = info
        route = info.lines.first?.id ?? 0
        if let record = vod.recent.first(where: { $0.id == item.id }),
           let (line, episode) = record.locate(in: info) {
            route = line.id
            if autoResume && !resumed {
                resumed = true
                playing = VODStart(line: line, episode: episode, seconds: record.seconds)
            }
        }
    }
}
