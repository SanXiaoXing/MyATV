import SwiftUI

struct SubscriptionLink: View {
    var body: some View {
        NavigationLink { SubscriptionView() } label: {
            Label("TVBox · 添加点播订阅", systemImage: "plus.rectangle")
        }
    }
}

struct SubscriptionView: View {
    @EnvironmentObject private var box: BoxStore
    @EnvironmentObject private var vod: VODStore
    @State private var input = ""
    @State private var removing: BoxSubscription?

    var body: some View {
        List {
            Section("TVBox 影视 · CMS 和 T4 点播") {
                TextField("输入 HTTPS 订阅地址或 JSON", text: $input)
                    .autocorrectionDisabled()
                Button(box.busy ? "正在读取…" : "导入订阅") {
                    Task { await box.add(input) }
                }.disabled(box.busy || input.isEmpty)
                if let notice = box.notice { Text(notice) }
            }
            ForEach(box.subscriptions) { sub in
                Section(sub.source?.host ?? "本地 JSON · " + (sub.sites.first?.name ?? "")) {
                    ForEach(sub.sites) { site in
                        Button { box.select(site) } label: {
                            HStack {
                                Text(site.name)
                                Spacer()
                                Text(site.type == 4 ? "T4" : "CMS")
                                if box.active == site { Image(systemName: "checkmark") }
                            }
                        }
                    }
                    if let url = sub.source {
                        Button("刷新订阅") { Task { await box.add(url.absoluteString) } }.disabled(box.busy)
                    }
                    Button("删除订阅", role: .destructive) { removing = sub }.disabled(box.busy)
                }
            }
        }
        .alert("删除此订阅、所属站点及对应的追剧和续看记录？", isPresented: Binding(
            get: { removing != nil }, set: { if !$0 { removing = nil } }
        ), presenting: removing) { sub in
            Button("取消", role: .cancel) {}
            Button("删除", role: .destructive) {
                box.remove(sub)
                if !box.subscriptions.contains(where: { $0.id == sub.id }) {
                    vod.removeSite(Set(sub.sites.map(\.id)))
                }
            }
        }
    }
}
