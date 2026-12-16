import Foundation

enum DouyinError: LocalizedError {
    case unavailable, webPage, signIn, expired, cancelled, storage, rejected(Int)

    var errorDescription: String? {
        switch self {
        case .unavailable: return "抖音未返回可用数据，可能需要平台验证。请稍后重试。"
        case .webPage: return "抖音返回了网页，原生请求无法继续。可在账号页尝试临时网页登录。"
        case .signIn: return "需要登录抖音，请扫码登录后重试。"
        case .expired: return "二维码已过期，请刷新。"
        case .cancelled: return "已取消登录。"
        case .storage: return "无法安全保存登录状态。"
        case .rejected(let code): return "抖音请求失败（\(code)），请稍后重试。"
        }
    }
}

enum DouyinSource: Hashable {
    case feed, videos(String), users(String), posts(String), following(String), saved
}

struct DouyinAuthor: Identifiable {
    let id: String
    let name: String
    let avatar: URL?
}

struct DouyinVideo: Identifiable {
    let id: String
    let title: String
    let author: DouyinAuthor?
    let cover: URL?
    let sources: [URL]
}

typealias DouyinJSON = [String: Any]

struct DouyinPage {
    var videos: [DouyinVideo] = []
    var authors: [DouyinAuthor] = []
    var next: Int?

    mutating func append(_ page: DouyinPage) {
        var ids = Set(videos.map(\.id))
        var users = Set(authors.map(\.id))
        videos += page.videos.filter { ids.insert($0.id).inserted }
        authors += page.authors.filter { users.insert($0.id).inserted }
        next = page.next
    }

    static func object(_ data: Data) throws -> DouyinJSON {
        if data.first(where: { ![9, 10, 13, 32].contains($0) }) == 60 {
            throw DouyinError.webPage
        }
        guard let json = try? JSONSerialization.jsonObject(with: data) as? DouyinJSON,
              !json.isEmpty else { throw DouyinError.unavailable }
        if let code = json["status_code"] as? Int, code != 0 {
            if code == 2483 || code == 8 { throw DouyinError.signIn }
            throw DouyinError.rejected(code)
        }
        return json
    }

    private static func links(_ value: Any?) -> [URL] {
        let address = value as? DouyinJSON
        return (address?["url_list"] as? [String] ?? []).compactMap { raw in
            guard let url = URL(string: raw), url.scheme == "https", url.host != nil,
                  url.user == nil, url.password == nil else { return nil }
            return url
        }
    }

    static func author(_ value: Any?) -> DouyinAuthor? {
        guard let user = value as? DouyinJSON,
              let id = user["sec_uid"] as? String, !id.isEmpty else { return nil }
        return DouyinAuthor(id: id, name: user["nickname"] as? String ?? "抖音用户",
                            avatar: links(user["avatar_thumb"]).first)
    }

    private static func video(_ raw: DouyinJSON) -> DouyinVideo? {
        let type = raw["aweme_type"] as? Int ?? 0
        guard ![2, 68, 101].contains(type), raw["cell_room"] as? DouyinJSON == nil,
              raw["is_ads"] as? Bool != true, let media = raw["video"] as? DouyinJSON,
              let id = raw["aweme_id"] as? String, !id.isEmpty else { return nil }
        var urls = links(media["play_addr"])
        for gear in media["bit_rate"] as? [DouyinJSON] ?? [] {
            if gear["format"] as? String == "dash" { continue }
            urls += links(gear["play_addr"])
        }
        var seen = Set<URL>()
        urls = urls.filter { seen.insert($0).inserted }
        guard !urls.isEmpty else { return nil }
        let title = (raw["desc"] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        return DouyinVideo(id: id, title: title.isEmpty ? "抖音作品" : title,
                           author: author(raw["author"]),
                           cover: links(media["cover"]).first ?? links(media["origin_cover"]).first,
                           sources: urls)
    }

    static func parse(_ data: Data, source: DouyinSource, cursor: Int) throws -> DouyinPage {
        let json = try object(data)
        var page = DouyinPage()
        let more = (json["has_more"] as? NSNumber)?.boolValue == true
        func rows(_ key: String) throws -> [DouyinJSON] {
            guard let items = json[key] as? [DouyinJSON] else { throw DouyinError.unavailable }
            return items
        }
        switch source {
        case .users, .following:
            let users: [DouyinJSON]
            if case .users = source {
                users = try rows("user_list").compactMap { $0["user_info"] as? DouyinJSON }
            } else {
                users = try rows("followings")
            }
            page.authors = users.compactMap(author)
            if more && !users.isEmpty { page.next = cursor + users.count }
        case .videos:
            let cards = try rows("data")
            for card in cards {
                if let item = card["aweme_info"] as? DouyinJSON, let clip = video(item) {
                    page.videos.append(clip)
                }
                let mix = card["aweme_mix_info"] as? DouyinJSON
                page.videos += (card["aweme_list"] as? [DouyinJSON] ?? []).compactMap(video)
                page.videos += (mix?["mix_items"] as? [DouyinJSON] ?? []).compactMap(video)
            }
            if more && !cards.isEmpty { page.next = cursor + cards.count }
        case .feed, .posts, .saved:
            page.videos = try rows("aweme_list").compactMap(video)
            if source == .feed {
                if !page.videos.isEmpty { page.next = cursor + 1 }
            } else if more, let next = json[source == .saved ? "cursor" : "max_cursor"] as? Int,
                      next > 0, next != cursor {
                page.next = next
            }
        }
        var result = DouyinPage()
        result.append(page)
        return result
    }
}
