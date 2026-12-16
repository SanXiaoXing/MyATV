import Foundation

struct HongguoProgress: Codable, Identifiable {
    let show: HongguoSeries
    let videoID: String
    let seconds: Double
    let duration: Double
    var id: String { show.id }

    var episode: HongguoEpisode? { episode(in: show) }

    func episode(in current: HongguoSeries) -> HongguoEpisode? {
        guard current.id == id else { return nil }
        return current.episodes.first { $0.videoID == videoID }
    }

    var label: String {
        let number = episode?.id ?? 1
        guard seconds > 0 else { return "第 \(number) 集" }
        let time = String(format: "%02d:%02d", Int(seconds) / 60, Int(seconds) % 60)
        return "第 \(number) 集 · \(time)"
    }

    static func next(after episode: HongguoEpisode, in show: HongguoSeries) -> HongguoEpisode? {
        show.episodes.first { $0.id == episode.id + 1 }
    }

    static func resume(seconds: Double, duration: Double) -> Double {
        guard seconds.isFinite, duration.isFinite, seconds > 0, seconds < duration else { return 0 }
        return min(seconds, max(0, duration - 1))
    }
}

struct HongguoPlaybackRequest: Identifiable {
    let id = UUID()
    let episode: HongguoEpisode
    var seconds: Double = 0
    var preview = false
}
