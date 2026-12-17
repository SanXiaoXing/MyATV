import Combine
import SwiftUI

@MainActor
final class VODStore: ObservableObject {
    @Published private(set) var saved: [VODTitle] = []
    @Published private(set) var recent: [VODRecord] = []
    @Published private(set) var recommendations: [VODTitle] = []

    init() {
        let decoder = JSONDecoder()
        let defaults = UserDefaults.standard
        saved = (try? decoder.decode([VODTitle].self, from: defaults.data(forKey: "vod.saved") ?? Data())) ?? []
        recent = (try? decoder.decode([VODRecord].self, from: defaults.data(forKey: "vod.recent") ?? Data())) ?? []
        recommendations = (try? decoder.decode([VODTitle].self, from: defaults.data(forKey: "rr.home") ?? Data())) ?? []
    }

    func cache(_ items: [VODTitle]) {
        recommendations = Array(items.prefix(20))
        persist(recommendations, "rr.home")
    }

    func toggle(_ item: VODTitle) {
        if saved.contains(where: { $0.id == item.id }) { saved.removeAll { $0.id == item.id } }
        else { saved.insert(item, at: 0) }
        persist(saved, "vod.saved")
    }

    func update(_ item: VODTitle, line: VODLine, episode: VODEpisode?, seconds: Double = 0) {
        guard seconds.isFinite && seconds >= 0 else { return }
        recent.removeAll { $0.id == item.id }
        if let episode {
            recent.insert(VODRecord(item: item, line: line.name, lineID: line.id, index: episode.id,
                                    episodeName: episode.name, seconds: seconds), at: 0)
            recent = Array(recent.prefix(30))
        }
        persist(recent, "vod.recent")
    }

    func removeSite(_ ids: Set<String>) {
        recent.removeAll { ids.contains($0.item.site) }
        saved.removeAll { ids.contains($0.site) }
        persist(recent, "vod.recent")
        persist(saved, "vod.saved")
    }

    func clearSaved() { saved = []; persist(saved, "vod.saved") }
    func clearRecent() { recent = []; persist(recent, "vod.recent") }

    private func persist<T: Encodable>(_ items: T, _ key: String) {
        if let bytes = try? JSONEncoder().encode(items) { UserDefaults.standard.set(bytes, forKey: key) }
    }
}
