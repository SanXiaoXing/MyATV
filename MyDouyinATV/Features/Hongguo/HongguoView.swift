import SwiftUI

struct HongguoView: View {
    @State private var rank = HongguoRank.hot

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 46) {
                HStack(spacing: 32) {
                    NavigationLink {
                        HongguoSearchView()
                    } label: { Label("搜索", systemImage: "magnifyingglass") }
                    ForEach(HongguoRank.allCases) { option in
                        Button {
                            rank = option
                        } label: {
                            HStack {
                                if rank == option { Image(systemName: "checkmark") }
                                Text(option.title)
                            }
                        }
                    }
                }
                .focusSection()
                HongguoRanking(rank: rank)
                    .id(rank)
            }
            .padding(.vertical, 52)
        }
        .background {
            LinearGradient(colors: [.orange.opacity(0.16), .black], startPoint: .topLeading, endPoint: .center)
                .ignoresSafeArea()
        }
    }
}

struct HongguoRanking: View {
    let rank: HongguoRank
    var home = false
    @EnvironmentObject private var store: HongguoStore

    var body: some View {
        let state = store[rank]
        VStack(alignment: .leading, spacing: 20) {
            HStack {
                Image(systemName: Platform.hongguo.icon).foregroundStyle(Platform.hongguo.tint)
                Text(home ? "红果短剧" : rank.title).font(.headline)
                Spacer()
                if state.loading { ProgressView() }
                if home { NavigationLink("全部") { HongguoView() } }
                Button("刷新") { store.load(rank, refresh: true) }.disabled(state.loading)
            }
            if let error = state.error {
                HStack {
                    Text(error).font(.callout)
                    Button("重试") { store.load(rank, refresh: state.next == nil) }
                }
            } else if state.items.isEmpty && !state.loading && state.next == nil {
                Text("当前榜单暂无作品")
            }
            if !state.items.isEmpty {
                if home {
                    HongguoShelf(items: Array(state.items.prefix(10)))
                } else {
                    HongguoGrid(items: state.items)
                }
            }
            if !home && state.next != nil && state.error == nil {
                Button("加载下一页") { store.load(rank) }.disabled(state.loading)
            }
        }
        .onAppear { store.start(rank) }
    }
}

private struct HongguoSearchView: View {
    @EnvironmentObject private var store: HongguoStore
    @State private var query = ""
    @State private var expand = false

    var body: some View {
        let keyword = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let matches = store.search(keyword)
        let ranks = HongguoRank.allCases.map { store[$0] }
        ScrollView {
            VStack(alignment: .leading, spacing: 32) {
                TextField("搜索红果榜单中的剧名、标签或演员", text: $query)
                HStack {
                    Text("已加载的榜单中匹配 \(matches.count) 部").font(.callout)
                    Spacer()
                    if ranks.contains(where: { $0.loading }) { ProgressView() }
                    if ranks.contains(where: { $0.next != nil && $0.error == nil }) {
                        Button(expand ? "加载中" : "搜索更多榜单页") { expand = true }.disabled(expand)
                    }
                    if !query.isEmpty { Button("清空") { query = "" } }
                }
                if ranks.contains(where: { $0.error != nil }) {
                    Text("部分榜单未能加载，请重试。")
                    Button("重试失败的榜单") {
                        for rank in HongguoRank.allCases where store[rank].error != nil {
                            store.load(rank, refresh: store[rank].next == nil)
                        }
                    }
                }
                if matches.isEmpty && !ranks.contains(where: { $0.loading }) {
                    Text("没有匹配的作品，请尝试其他关键词。")
                }
                HongguoGrid(items: matches)
            }
            .padding(.vertical, 45)
        }
        .onAppear { HongguoRank.allCases.forEach { store.start($0) } }
        .task(id: expand) {
            guard expand else { return }
            await store.expandSearch()
            expand = false
        }
    }
}

private struct HongguoGrid: View {
    let items: [HongguoSeries]

    var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 265), spacing: 38)], spacing: 40) {
            ForEach(items) { show in HongguoCard(show: show) }
        }
        .padding(.vertical, 24)
    }
}

struct HongguoShelf: View {
    let items: [HongguoSeries]

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            LazyHStack(spacing: 38) {
                ForEach(items) { show in HongguoCard(show: show).frame(width: 270) }
            }.padding(.vertical, 26)
        }
        .scrollClipDisabled()
        .focusSection()
    }
}

private struct HongguoCard: View {
    let show: HongguoSeries

    var body: some View {
        NavigationLink {
            HongguoDetailView(show: show)
        } label: {
            HongguoCover(show: show)
                .overlay(alignment: .bottomLeading) {
                    LinearGradient(colors: [.clear, .black.opacity(0.95)],
                                   startPoint: .center, endPoint: .bottom)
                    VStack(alignment: .leading, spacing: 8) {
                        Text(show.title).font(.system(size: 27, weight: .semibold)).lineLimit(2)
                        if let count = show.episodeCount { Text("\(count) 集").font(.caption) }
                    }
                    .foregroundStyle(.white)
                    .padding(16)
                }
        }
        .buttonStyle(.card)
        .accessibilityLabel(show.title)
    }
}

struct HongguoCover: View {
    let show: HongguoSeries
    var body: some View {
        Color.gray.opacity(0.2)
            .aspectRatio(0.72, contentMode: .fit)
            .overlay {
                AsyncImage(url: show.coverURL) { phase in
                    if let image = phase.image {
                        image.resizable().scaledToFill()
                    } else {
                        Image(systemName: "film").font(.largeTitle)
                    }
                }
            }
            .clipped()
    }
}
