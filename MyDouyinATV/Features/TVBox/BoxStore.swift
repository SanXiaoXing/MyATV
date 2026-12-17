import Combine
import SwiftUI

@MainActor
final class BoxStore: ObservableObject {
    @Published private(set) var subscriptions: [BoxSubscription] = []
    @Published private(set) var active: BoxSite?
    @Published private(set) var busy = false
    @Published var notice: String?
    private let key = "box.subscriptions.v1"

    init() {
        if let bytes = UserDefaults.standard.data(forKey: key),
           let list = try? JSONDecoder().decode([BoxSubscription].self, from: bytes) {
            subscriptions = list
            let saved = UserDefaults.standard.string(forKey: key + ".site")
            active = list.flatMap(\.sites).first { $0.id == saved } ?? list.first?.sites.first
        }
    }

    func select(_ site: BoxSite?) {
        active = site
        UserDefaults.standard.set(site?.id, forKey: key + ".site")
    }

    func site(_ id: String) -> BoxSite? {
        subscriptions.flatMap(\.sites).first { $0.id == id }
    }

    private func commit(_ list: [BoxSubscription]) throws {
        let data = try JSONEncoder().encode(list)
        guard data.count < 400_000 else { throw VODError.message("站点配置过大，请精简订阅后重试。") }
        UserDefaults.standard.set(data, forKey: key)
        subscriptions = list
    }

    func add(_ input: String) async {
        guard !busy else { return }
        busy = true
        notice = nil
        defer { busy = false }
        do {
            let text = input.trimmingCharacters(in: .whitespacesAndNewlines)
            let source = text.hasPrefix("{") ? nil : TVBoxClient.url(text)
            let bytes: Data
            if let source { bytes = try await TVBoxClient.download(source) }
            else if text.hasPrefix("{") { bytes = Data(text.utf8) }
            else { throw VODError.message("请输入订阅网址或完整的 JSON 配置。") }
            let existing = subscriptions.first { source != nil && $0.source == source }
            let sub = try TVBoxClient.subscription(bytes, source: source, id: existing?.id ?? UUID().uuidString)
            try Task.checkCancellation()
            try commit(subscriptions.filter { $0.id != sub.id } + [sub])
            if existing == nil || active == nil || existing?.sites.contains(where: { $0.id == active?.id }) == true {
                select(sub.sites.first { $0.id == active?.id } ?? sub.sites.first)
            }
            notice = "已载入 \(sub.sites.count) 个站点，跳过 \(sub.skipped) 个 T3 站点。"
        } catch { notice = error.localizedDescription }
    }

    func remove(_ sub: BoxSubscription) {
        guard !busy else { return }
        do {
            try commit(subscriptions.filter { $0.id != sub.id })
            if sub.sites.contains(where: { $0.id == active?.id }) { select(subscriptions.first?.sites.first) }
            notice = "已删除订阅"
        } catch { notice = error.localizedDescription }
    }
}
