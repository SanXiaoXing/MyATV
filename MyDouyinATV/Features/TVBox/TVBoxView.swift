import SwiftUI

struct TVBoxView: View {
    @EnvironmentObject private var store: BoxStore
    var home = false

    var body: some View {
        if let site = store.active {
            if home {
                BoxResults(site: site, home: true).id(site)
            } else {
                ScrollView {
                    BoxResults(site: site, home: false).id(site).padding(.vertical, 48)
                }
            }
        } else if home {
            SubscriptionLink()
        } else {
            VStack(alignment: .leading, spacing: 40) {
                PageTitle(title: "TVBox 影视", subtitle: "添加 CMS 或 T4 订阅后即可浏览点播站点。")
                SubscriptionLink()
            }
        }
    }
}

private struct BoxResults: View {
    let site: BoxSite
    let home: Bool
    @State private var query = ""
    @State private var action = BoxAction.home
    @State private var items: [VODTitle] = []
    @State private var categories: [BoxCategory] = []
    @State private var revision = UUID()
    @State private var completed: UUID?
    @State private var loading = false
    @State private var error: String?
    @State private var page = 1
    @State private var more = false

    var body: some View {
        VStack(alignment: .leading, spacing: 30) {
            HStack {
                Label("TVBox · " + site.name, systemImage: "tv").font(.headline)
                Spacer()
                if home { NavigationLink("全部") { TVBoxView() } }
                NavigationLink("切换站点") { SubscriptionView() }
                Button("刷新") { request(.home) }
            }
            if !home {
                HStack {
                    TextField("在当前站点搜索", text: $query).onSubmit { search() }
                    Button("搜索") { search() }
                }
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 28) {
                        Button("推荐") { request(.home) }
                        ForEach(categories) { category in
                            Button(category.title) { request(.category(category.id)) }
                        }
                    }.padding(.vertical, 18)
                }.scrollClipDisabled()
                if case .search(let word) = action { Text("搜索 · " + word) }
                if case .category(let id) = action {
                    Text(categories.first { $0.id == id }?.title ?? "分类")
                }
            }
            if loading { ProgressView() }
            if let error {
                HStack {
                    Text(error).font(.callout)
                    Button("重试") { revision = UUID() }
                }
            } else if items.isEmpty && !loading {
                Text("未找到点播内容")
            }
            if home {
                if !items.isEmpty { VODShelf(items: Array(items.prefix(12))) }
            } else {
                VODGrid(items: items)
                if more && !loading && error == nil {
                    Button("下一页") { page += 1; revision = UUID() }
                }
            }
        }
        .task(id: revision) {
            let current = revision
            guard completed != current else { return }
            loading = true
            error = nil
            do {
                var result = try await TVBoxClient.page(site, action, number: page)
                guard current == revision, !Task.isCancelled else { return }
                if action == .home {
                    categories = result.categories
                    if result.items.isEmpty, let first = categories.first {
                        action = .category(first.id)
                        result = try await TVBoxClient.page(site, action, number: 1)
                    }
                }
                guard current == revision, !Task.isCancelled else { return }
                if page == 1 { items = [] }
                var ids = Set(items.map(\.id))
                let additions = result.items.filter { ids.insert($0.id).inserted }
                items.append(contentsOf: additions)
                more = result.more && !additions.isEmpty && action != .home
                completed = current
            } catch {
                guard current == revision, !Task.isCancelled else { return }
                self.error = error.localizedDescription
            }
            loading = false
        }
    }

    private func search() {
        let word = query.trimmingCharacters(in: .whitespacesAndNewlines)
        if !word.isEmpty { request(.search(word)) }
    }

    private func request(_ next: BoxAction) {
        if next != action { items = [] }
        action = next
        more = false
        page = 1
        revision = UUID()
    }
}
