import Combine
import SwiftUI

final class LibraryStore: ObservableObject {
    @Published private(set) var hongguo: [HongguoSeries] = []
    private let hongguoKey = "library.hongguo.v1"
    private let progressKey = "library.hongguo.progress.v1"
    @Published private(set) var recentHongguo: [HongguoProgress] = []

    init() {
        if let data = UserDefaults.standard.data(forKey: progressKey),
           let records = try? JSONDecoder().decode([HongguoProgress].self, from: data) {
            recentHongguo = records.filter { $0.episode != nil }
        }
        if let data = UserDefaults.standard.data(forKey: hongguoKey),
           let shows = try? JSONDecoder().decode([HongguoSeries].self, from: data) {
            hongguo = shows
        }
    }

    func saveProgress(_ show: HongguoSeries, _ episode: HongguoEpisode?, seconds: Double = 0, duration: Double = 0) {
        var updated = recentHongguo.filter { $0.id != show.id }
        if let episode {
            guard seconds.isFinite, duration.isFinite, seconds >= 0, duration >= seconds else { return }
            updated.insert(HongguoProgress(show: show, videoID: episode.videoID,
                                          seconds: seconds, duration: duration), at: 0)
        }
        recentHongguo = Array(updated.prefix(24))
        if let data = try? JSONEncoder().encode(recentHongguo) {
            UserDefaults.standard.set(data, forKey: progressKey)
        }
    }

    func clearProgress() {
        recentHongguo.removeAll()
        UserDefaults.standard.removeObject(forKey: progressKey)
    }

    func toggleHongguo(_ show: HongguoSeries) {
        if hongguo.contains(where: { $0.id == show.id }) {
            hongguo.removeAll { $0.id == show.id }
        } else {
            hongguo.insert(show, at: 0)
        }
        if let data = try? JSONEncoder().encode(hongguo) {
            UserDefaults.standard.set(data, forKey: hongguoKey)
        }
    }

    func clear() {
        hongguo.removeAll()
        UserDefaults.standard.removeObject(forKey: hongguoKey)
    }

}
