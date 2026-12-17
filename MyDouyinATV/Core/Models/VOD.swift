import Foundation

struct VODTitle: Codable, Identifiable {
    let site: String
    let key: String
    let title: String
    let cover: URL?
    let note: String
    var id: String { site + "|" + key }
    var isRenren: Bool { site == "renren" }
}

struct VODEpisode: Identifiable {
    let id: Int
    let name: String
    let value: String
}

struct VODLine: Identifiable {
    let id: Int
    let name: String
    let episodes: [VODEpisode]

    func next(after current: VODEpisode) -> VODEpisode? {
        guard let index = episodes.firstIndex(where: { $0.id == current.id }),
              episodes.indices.contains(index + 1) else { return nil }
        let next = episodes[index + 1]
        return next.id == current.id + 1 ? next : nil
    }
}

struct VODDetail {
    let summary: String
    let lines: [VODLine]
}

struct VODRecord: Codable, Identifiable {
    let item: VODTitle
    let line: String
    let lineID: Int
    let index: Int
    let episodeName: String
    let seconds: Double
    var id: String { item.id }

    func locate(in detail: VODDetail) -> (VODLine, VODEpisode)? {
        guard let route = detail.lines.first(where: { $0.name == line && $0.id == lineID }),
              let episode = route.episodes.first(where: { $0.id == index && $0.name == episodeName })
                ?? route.episodes.first(where: { $0.name == episodeName }) else { return nil }
        return (route, episode)
    }
}

enum VODError: LocalizedError {
    case message(String)
    var errorDescription: String? {
        switch self { case .message(let text): return text }
    }
}
