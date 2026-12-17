import Combine
import SwiftUI

@MainActor
final class DouyinList: ObservableObject {
    @Published private(set) var page = DouyinPage()
    @Published private(set) var loading = false
    @Published private(set) var error: String?
    private var loaded = false
    let source: DouyinSource
    let client: DouyinClient

    init(source: DouyinSource, client: DouyinClient) {
        self.source = source
        self.client = client
    }

    func load(restart: Bool = false) async {
        guard !loading else { return }
        let cursor = restart || !loaded ? 0 : page.next
        guard let cursor else { return }
        loading = true
        defer { loading = false }
        error = nil
        do {
            let result = try await client.page(source, cursor: cursor)
            try Task.checkCancellation()
            if restart { page = result } else { page.append(result) }
            loaded = true
        } catch where !Task.isCancelled {
            self.error = error.localizedDescription
        } catch {}
    }

    func start() async {
        if !loaded && error == nil { await load() }
    }
}

struct DouyinView: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 54) {
                HStack(spacing: 32) {
                    NavigationLink { DouyinSearchView() } label: {
                        Label("搜索", systemImage: "magnifyingglass")
                    }
                    NavigationLink("热搜榜") { DouyinTrendsView() }
                    NavigationLink("关注") { DouyinPrivateView(following: true) }
                    NavigationLink("收藏") { DouyinPrivateView(following: false) }
                    NavigationLink("账号") { DouyinAccountView() }
                }.focusSection()
                DouyinResults(source: .feed, title: "推荐")
            }
            .padding(.vertical, 64)
        }
        .background {
            LinearGradient(colors: [.cyan.opacity(0.15), .black], startPoint: .topLeading, endPoint: .center)
                .ignoresSafeArea()
        }
    }
}

private struct DouyinSearchView: View {
    @State private var query = ""
    @State private var source: DouyinSource?
    private var keyword: String { query.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 42) {
                TextField("搜索抖音作品或用户", text: $query)
                    .onSubmit { if !keyword.isEmpty { source = .videos(keyword) } }
                HStack {
                    Button("搜视频") { source = .videos(keyword) }
                    Button("搜用户") { source = .users(keyword) }
                }.disabled(keyword.isEmpty)
                if let source {
                    switch source {
                    case .videos(let word): DouyinResults(source: source, title: "视频 · " + word)
                    case .users(let word): DouyinResults(source: source, title: "用户 · " + word)
                    default: EmptyView()
                    }
                } else {
                    DouyinTrendsView { word in
                        query = word
                        source = .videos(word)
                    }
                }
            }
            .padding(.vertical, 50)
        }
    }
}

struct DouyinPrivateView: View {
    let following: Bool
    @EnvironmentObject private var account: DouyinAccount
    @State private var login = false

    var body: some View {
        if let user = account.user {
            DouyinResults(source: following ? .following(user.id) : .saved,
                          title: following ? "我的关注" : "我的收藏")
        } else {
            VStack(spacing: 36) {
                Text(following ? "登录后查看关注的作者" : "登录后查看收藏的作品")
                Button("扫码登录") { login = true }
            }
            .sheet(isPresented: $login) { DouyinLoginView() }
        }
    }
}

struct DouyinAuthorView: View {
    let author: DouyinAuthor

    var body: some View {
        VStack(alignment: .leading, spacing: 48) {
            HStack(spacing: 28) {
                AsyncImage(url: author.avatar) { image in
                    image.resizable().scaledToFill()
                } placeholder: { Image(systemName: "person.circle") }
                    .frame(width: 110, height: 110).clipShape(Circle())
                Text(author.name).font(.title.bold())
            }
            DouyinResults(source: .posts(author.id), title: "作者作品")
        }
    }
}

struct DouyinResults: View {
    let source: DouyinSource
    let title: String
    var home = false
    @EnvironmentObject private var account: DouyinAccount

    var body: some View {
        DouyinShelf(list: DouyinList(source: source, client: account.client), title: title, home: home)
            .id(source)
            .id(ObjectIdentifier(account.client))
    }
}

private struct DouyinShelf: View {
    @StateObject var list: DouyinList
    let title: String
    let home: Bool
    @State private var login = false
    @State private var playing: DouyinVideo?

    var body: some View {
        VStack(alignment: .leading, spacing: 26) {
            HStack {
                Label(title, systemImage: "music.note").font(.headline).lineLimit(1)
                Spacer()
                if home { NavigationLink("全部") { DouyinView() } }
                Button(list.error == nil ? "刷新" : "重试") {
                    Task { await list.load(restart: true) }
                }.disabled(list.loading)
            }
            if let error = list.error {
                HStack {
                    Text(error).font(.callout).foregroundStyle(.secondary)
                    if home { NavigationLink("浏览热搜") { DouyinTrendsView() } }
                    Button("扫码登录") { login = true }
                }
            }
            if list.loading { ProgressView("正在加载") }
            if !list.page.videos.isEmpty || !list.page.authors.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 38) {
                        ForEach(list.page.authors) { author in
                            NavigationLink {
                                DouyinAuthorView(author: author)
                            } label: {
                                VStack {
                                    AsyncImage(url: author.avatar) { image in
                                        image.resizable().scaledToFill()
                                    } placeholder: { Image(systemName: "person.circle") }
                                        .frame(width: 145, height: 145).clipShape(Circle())
                                    Text(author.name).lineLimit(1).frame(width: 255)
                                }.padding(18)
                            }
                        }
                        ForEach(list.page.videos) { video in
                            Button { playing = video } label: {
                                DouyinCard(video: video)
                            }.buttonStyle(.card)
                        }
                        if !home && list.page.next != nil { more }
                    }.padding(.vertical, 28)
                }
                .scrollClipDisabled()
            } else if !list.loading && list.error == nil {
                Text("本页暂无可展示的内容").foregroundStyle(.secondary)
                if list.page.next != nil { more }
            }
        }
        .focusSection()
        .task { await list.start() }
        .sheet(isPresented: $login) { DouyinLoginView() }
        .fullScreenCover(item: $playing) { video in
            DouyinPlayer(list: list, initial: video)
        }
    }

    private var more: some View {
        Button("加载更多") { Task { await list.load() } }.disabled(list.loading)
    }
}

private struct DouyinCard: View {
    let video: DouyinVideo

    var body: some View {
        AsyncImage(url: video.cover) { image in
            image.resizable().scaledToFill()
        } placeholder: { ZStack { Color.gray.opacity(0.3); Image(systemName: "play.fill") } }
            .frame(width: 380, height: 245).clipped()
            .overlay(alignment: .bottomLeading) {
                LinearGradient(colors: [.clear, .black.opacity(0.95)], startPoint: .top, endPoint: .bottom)
                VStack(alignment: .leading, spacing: 6) {
                    Text(video.title).lineLimit(2).font(.system(size: 26, weight: .semibold))
                    if let author = video.author { Text(author.name).font(.caption).lineLimit(1) }
                }.foregroundStyle(.white).padding(18)
            }
    }
}
