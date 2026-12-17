import SwiftUI

enum RenrenCatalog {
    static let home = URL(string: "https://mh.yichengwlkj.com/pc")!
    static let channels = ["精选", "电影", "美剧", "韩剧", "日剧", "英剧", "短剧", "热播榜"]

    static func page(_ item: VODTitle, episode: Int = 1) -> URL? {
        guard item.isRenren, item.key.range(of: #"^[0-9]+$"#, options: .regularExpression) != nil,
              episode > 0 else { return nil }
        return URL(string: "https://mh.yichengwlkj.com/pc/drama/\(item.key)?episodeNo=\(episode)")
    }

    static let cards = #"""
    (() => {
      const items = [];
      const links = [...document.querySelectorAll('main a[href*="/drama/"]')];
      if (window.__atvPreviousCards === links.map(a=>a.href).join('|')) return '[]';
      for (const link of links) {
        const id = new URL(link.href).pathname.match(/\/drama\/(\d+)$/)?.[1];
        const img = link.querySelector('img[alt]:not([alt*="收藏"])');
        const title = img?.alt || link.innerText.split('\n').filter(Boolean)[0];
        if (id && title) items.push({id, title, cover:img?.currentSrc || img?.src || ''});
      }
      return JSON.stringify(items);
    })()
    """#

    static let detail = #"""
    (() => {
      const grid = Array.from(document.querySelectorAll('div.grid')).find(g =>
        Array.from(g.children).some(e => e.textContent.trim() === '1'));
      const episodes = grid ? Array.from(grid.children).map(e=>e.textContent.trim()).filter(x=>/^\d+$/.test(x)) : [];
      const synopsis = Array.from(document.querySelectorAll('[title]')).map(e=>e.title).find(t=>t.length>24);
      return JSON.stringify({episodes,summary:synopsis||''});
    })()
    """#

    static func parse(_ raw: String) -> [VODTitle] {
        guard let rows = try? JSONDecoder().decode([[String: String]].self, from: Data(raw.utf8)) else { return [] }
        var ids = Set<String>()
        return rows.compactMap { row in
            guard let id = row["id"], !id.isEmpty, id.allSatisfy(\.isNumber), let name = row["title"],
                  !name.isEmpty, !TVBoxClient.excluded(name), ids.insert(id).inserted else { return nil }
            return VODTitle(site: "renren", key: id, title: name,
                            cover: TVBoxClient.url(row["cover"] ?? ""), note: "人人视频")
        }
    }

    static func parseDetail(_ raw: String) -> VODDetail? {
        guard let row = try? JSONSerialization.jsonObject(with: Data(raw.utf8)) as? BoxJSON,
              let labels = row["episodes"] as? [String] else { return nil }
        let episodes = Set(labels.compactMap { Int($0) }.filter { $0 > 0 }).sorted().map {
            VODEpisode(id: $0, name: "第 \($0) 集", value: String($0))
        }
        guard !episodes.isEmpty else { return nil }
        return VODDetail(summary: row["summary"] as? String ?? "",
                         lines: [VODLine(id: 0, name: "人人视频", episodes: episodes)])
    }
}

struct RenrenReader: View {
    let url: URL
    var channel = "精选"
    let script: String
    let receive: (String) -> Bool
    let failure: (String) -> Void
    @StateObject private var session = SiteWebSession()
    @State private var switched = false
    @State private var done = false

    var body: some View {
        ZStack {
            if let view = session.webView { WebSurface(view: view).allowsHitTesting(false) }
        }
        .frame(width: 1280, height: 720)
        .opacity(0)
        .accessibilityHidden(true)
        .task {
            session.open(.renren(url))
            guard session.webView != nil else { failure(session.status); return }
            for _ in 0..<28 {
                do { try await Task.sleep(nanoseconds: 600_000_000) } catch { return }
                if done { return }
                if channel != "精选" && !switched {
                    guard RenrenCatalog.channels.contains(channel) else { break }
                    session.readRenren("""
                    (() => {
                      const tab = [...document.querySelectorAll('div.cursor-pointer')].find(e=>e.textContent.trim()==='\(channel)');
                      if (!tab || !document.querySelector('main a[href*="/drama/"]')) return '';
                      window.__atvPreviousCards = [...document.querySelectorAll('main a[href*="/drama/"]')].map(a=>a.href).join('|');
                      tab.click(); return 'clicked';
                    })()
                    """) { switched = $0 == "clicked" }
                } else {
                    session.readRenren(script) { raw in
                        if !done && receive(raw) { done = true }
                    }
                }
            }
            if !done { failure("官网暂未返回可用内容，可重试或打开官网。") }
        }
        .onDisappear { session.close() }
    }
}

struct RenrenView: View {
    @EnvironmentObject private var vod: VODStore
    @State private var channel = "精选"
    @State private var items: [VODTitle] = []
    @State private var keyword = ""
    @State private var error: String?
    @State private var loading = true
    @State private var web = false
    @State private var revision = UUID()

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 32) {
                HStack {
                    TextField("搜索当前频道已加载的作品", text: $keyword)
                    Button("刷新") { load(channel) }
                    Button("官网") { web = true }
                }
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 26) {
                        ForEach(RenrenCatalog.channels, id: \.self) { name in
                            Button(name == channel ? "✓ " + name : name) { load(name) }
                        }
                    }.padding(.vertical, 20)
                }.scrollClipDisabled()
                if let error { Text(error) }
                if loading { ProgressView("正在加载人人视频") }
                let filtered = items.filter { keyword.isEmpty || $0.title.localizedCaseInsensitiveContains(keyword) }
                if !loading && filtered.isEmpty && error == nil { Text("没有匹配的作品") }
                VODGrid(items: filtered)
            }.padding(.vertical, 48)
        }
        .background {
            if loading {
                let requestID = revision
                RenrenReader(url: RenrenCatalog.home, channel: channel, script: RenrenCatalog.cards) { raw in
                    guard requestID == revision, loading else { return true }
                    let results = RenrenCatalog.parse(raw)
                    guard !results.isEmpty else { return false }
                    items = results
                    if channel == "精选" { vod.cache(results) }
                    loading = false
                    return true
                } failure: { message in
                    guard requestID == revision, loading else { return }
                    error = message
                    loading = false
                }
                .id(revision)
            }
        }
        .fullScreenCover(isPresented: $web) { SiteBrowser(page: .renren(RenrenCatalog.home)) }
    }

    private func load(_ name: String) {
        if name != channel { items = []; keyword = "" }
        channel = name
        error = nil
        revision = UUID()
        loading = true
    }
}
