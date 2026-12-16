import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

enum HongguoRank: String, CaseIterable, Identifiable {
    case hot = "hot-drama"
    case real = "hot-real-drama"
    case comic = "hot-comic-drama"
    case ai = "hot-ai-drama"

    var id: String { rawValue }
    var title: String {
        switch self {
        case .hot: return "热播榜"
        case .real: return "真人剧"
        case .comic: return "漫剧"
        case .ai: return "AI 剧"
        }
    }
}

struct HongguoSeries: Codable, Identifiable {
    let seriesId: String
    let title: String
    let cover: String
    let tags: [String]?
    let description: String?
    let episodeCount: Int?
    let openEpisodeCount: Int?
    let episodeVids: [String]?
    let scoreText: String?
    let heatText: String?
    let playHref: String?
    let reservationOnly: Bool?
    let isPaid: Bool?

    var id: String { seriesId }
    var coverURL: URL? {
        guard let url = URL(string: cover), url.scheme == "https",
              let host = url.host, host.hasSuffix(".byteimg.com") || host.hasSuffix(".fqnovelstatic.com")
        else { return nil }
        return url
    }

    var episodes: [HongguoEpisode] {
        guard reservationOnly != true, isPaid != true,
              playHref == "/player/" + id, id.range(of: #"^[0-9]+$"#, options: .regularExpression) != nil,
              let ids = episodeVids, let count = openEpisodeCount, count > 0 else { return [] }
        return ids.prefix(min(count, max(0, episodeCount ?? count))).enumerated().compactMap { offset, vid in
            guard vid.range(of: #"^[A-Za-z0-9_-]+$"#, options: .regularExpression) != nil else { return nil }
            let path = "/player/" + id + (offset == 0 ? "" : "/" + vid)
            guard let url = URL(string: "https://hongguoduanju.com" + path) else { return nil }
            return HongguoEpisode(id: offset + 1, videoID: vid, url: url)
        }
    }

    func matches(_ keyword: String) -> Bool {
        keyword.isEmpty || title.localizedCaseInsensitiveContains(keyword) ||
            (tags ?? []).contains { $0.localizedCaseInsensitiveContains(keyword) }
    }
}

struct HongguoEpisode: Identifiable {
    let id: Int
    let videoID: String
    let url: URL

    var previewURL: URL? {
        URL(string: "https://hongguoduanju.com/video/public/\(videoID)/360p.mp4")
    }
}

struct HongguoPage: Decodable {
    struct Pagination: Decodable {
        let pageNum: Int
        let totalPages: Int
    }
    let rankList: [HongguoSeries]
    let pagination: Pagination

    private struct Envelope: Decodable {
        struct Route: Decodable {
            let content: HongguoPage?
        }
        let loaderData: [String: Route?]
    }

    static func decode(_ data: Data, rank: HongguoRank, page: Int) throws -> HongguoPage {
        // Read the server-rendered JSON only. Never evaluate scripts from the page.
        guard let html = String(data: data, encoding: .utf8),
              let start = html.range(of: "_ROUTER_DATA = ")?.upperBound,
              let end = html[start...].range(of: "};", options: .literal)?.lowerBound,
              let envelope = try? JSONDecoder().decode(Envelope.self, from: Data(html[start...end].utf8)),
              let route = envelope.loaderData["rank_\(rank.rawValue)/page"] ?? nil,
              let result = route.content, result.pagination.pageNum == page else {
            throw HongguoError.badPage
        }
        return result
    }
}

enum HongguoError: LocalizedError {
    case badPage
    var errorDescription: String? { "红果官网未返回可用榜单，请稍后重试。" }
}

enum HongguoClient {
    static func fetch(_ rank: HongguoRank, page: Int) async throws -> HongguoPage {
        let suffix = page > 1 ? "?page=\(page)" : ""
        guard let url = URL(string: "https://hongguoduanju.com/rank/" + rank.rawValue + suffix) else {
            throw HongguoError.badPage
        }
        var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 15)
        request.httpShouldHandleCookies = false
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse, http.statusCode == 200,
              http.url?.scheme == "https", http.url?.host == url.host else { throw HongguoError.badPage }
        return try HongguoPage.decode(data, rank: rank, page: page)
    }
}
