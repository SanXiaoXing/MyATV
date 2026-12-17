import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
#if canImport(FoundationXML)
import FoundationXML
#endif

typealias BoxJSON = [String: Any]

private func string(_ value: Any?) -> String {
    ((value as? String) ?? (value as? NSNumber)?.stringValue ?? "")
        .trimmingCharacters(in: .whitespacesAndNewlines)
}

struct BoxSite: Identifiable, Codable, Hashable {
    let id: String
    let name: String
    let api: URL
    let type: Int
    let extend: String
}

struct BoxSubscription: Identifiable, Codable {
    let id: String
    let source: URL?
    let sites: [BoxSite]
    let skipped: Int
}

struct BoxCategory: Identifiable {
    let id: String
    let title: String
}

struct BoxPage {
    var items: [VODTitle] = []
    var categories: [BoxCategory] = []
    var more = false
}

enum BoxAction: Hashable {
    case home, category(String), search(String), detail(String), play(String, String)
}

enum TVBoxClient {
    static func url(_ text: String, base: URL? = nil) -> URL? {
        guard !text.isEmpty, let url = URL(string: text, relativeTo: base)?.absoluteURL,
              ["https", "http"].contains(url.scheme?.lowercased() ?? ""), url.host != nil,
              url.user == nil, url.password == nil, url.pathExtension.lowercased() != "m3u" else { return nil }
        return url
    }

    static func excluded(_ title: String) -> Bool {
        ["直播", "电视台", "哔哩哔哩", "bilibili", "IPTV", "B站"].contains {
            title.localizedCaseInsensitiveContains($0)
        }
    }

    static func subscription(_ data: Data, source: URL?, id: String) throws -> BoxSubscription {
        guard let root = try JSONSerialization.jsonObject(with: data) as? BoxJSON,
              let rows = root["sites"] as? [BoxJSON] else { throw VODError.message("订阅需要包含 sites 列表。") }
        var seen = Set<String>()
        var skipped = 0
        let sites = rows.compactMap { row -> BoxSite? in
            let name = string(row["name"])
            let key = string(row["key"]).isEmpty ? name : string(row["key"])
            let api = string(row["api"])
            guard let type = Int(string(row["type"])), [0, 1, 4].contains(type) else {
                if string(row["type"]) == "3" { skipped += 1 }
                return nil
            }
            guard !key.isEmpty, !api.isEmpty, !excluded(name + " " + key + " " + api),
                  api.hasPrefix("https://") || api.hasPrefix("http://") || api.hasPrefix("/") || api.hasPrefix("./"),
                  let address = url(api, base: source), seen.insert(key).inserted else { return nil }
            var ext = string(row["ext"])
            if let value = row["ext"], JSONSerialization.isValidJSONObject(value),
               let bytes = try? JSONSerialization.data(withJSONObject: value) {
                ext = String(decoding: bytes, as: UTF8.self)
            }
            return BoxSite(id: id + "/" + key, name: name.isEmpty ? key : name, api: address, type: type, extend: ext)
        }
        guard !sites.isEmpty else {
            throw VODError.message("没有可用的 CMS 或 T4 点播站点。已跳过 \(skipped) 个 T3 站点。")
        }
        return BoxSubscription(id: id, source: source, sites: sites, skipped: skipped)
    }

    static func download(_ url: URL) async throws -> Data {
        var request = URLRequest(url: url, timeoutInterval: 18)
        request.httpShouldHandleCookies = false
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode),
              !data.isEmpty, data.count <= 8_388_608 else { throw VODError.message("站点响应不可用。") }
        return data
    }

    static func request(_ site: BoxSite, _ action: BoxAction, page: Int = 1) throws -> URL {
        guard var parts = URLComponents(url: site.api, resolvingAgainstBaseURL: false) else {
            throw VODError.message("无效的站点地址。")
        }
        var fields: [String: String] = [:]
        let listAction = site.type == 0 ? "videolist" : "detail"
        switch action {
        case .home: if site.type == 4 { fields["filter"] = "true" }
        case .category(let key): fields = ["ac": listAction, "t": key, "pg": String(page)]
        case .search(let text):
            fields = ["wd": text]
            if site.type != 4 { fields["ac"] = listAction; fields["pg"] = String(page) }
        case .detail(let id): fields = ["ac": listAction, "ids": id]
        case .play(let line, let value): fields = ["flag": line, "play": value]
        }
        if site.type == 4 && !site.extend.isEmpty { fields["extend"] = site.extend }
        let existing = (parts.queryItems ?? []).filter { fields[$0.name] == nil }
        let combined = existing + fields.map { URLQueryItem(name: $0.key, value: $0.value) }
        parts.queryItems = combined.isEmpty ? nil : combined
        parts.percentEncodedQuery = parts.percentEncodedQuery?.replacingOccurrences(of: "+", with: "%2B")
        guard let url = parts.url else { throw VODError.message("无法构建站点请求。") }
        return url
    }

    static func object(_ data: Data) throws -> BoxJSON {
        if String(decoding: data.prefix(120), as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines).hasPrefix("<") {
            return try BoxXML.parse(data)
        }
        guard let root = try JSONSerialization.jsonObject(with: data) as? BoxJSON else {
            throw VODError.message("站点没有返回有效数据。")
        }
        return root
    }

    static func decode(_ root: BoxJSON, site: BoxSite, page: Int) throws -> BoxPage {
        guard root["list"] is [BoxJSON] || root["class"] is [BoxJSON] else {
            throw VODError.message("站点未返回分类或点播列表。")
        }
        var seen = Set<String>()
        var categories = Set<String>()
        var result = BoxPage()
        for row in root["class"] as? [BoxJSON] ?? [] {
            let key = string(row["type_id"]), name = string(row["type_name"])
            if !key.isEmpty && !name.isEmpty && !excluded(name) && categories.insert(key).inserted {
                result.categories.append(BoxCategory(id: key, title: name))
            }
        }
        for row in root["list"] as? [BoxJSON] ?? [] {
            let key = string(row["vod_id"]), title = string(row["vod_name"])
            guard !title.isEmpty, !key.isEmpty, !excluded(title + string(row["type_name"])),
                  seen.insert(key).inserted else { continue }
            result.items.append(VODTitle(site: site.id, key: key, title: title,
                                         cover: url(string(row["vod_pic"]), base: site.api),
                                         note: string(row["vod_remarks"])))
        }
        result.more = (Int(string(root["pagecount"])) ?? 1) > page && !result.items.isEmpty
        return result
    }

    static func page(_ site: BoxSite, _ action: BoxAction, number: Int) async throws -> BoxPage {
        let root = try object(await download(request(site, action, page: number)))
        var page = try decode(root, site: site, page: number)
        if case .search = action, site.type == 4 { page.more = false }
        return page
    }

    static func detail(_ row: BoxJSON) throws -> VODDetail {
        let names = string(row["vod_play_from"]).components(separatedBy: "$$$")
        let groups = string(row["vod_play_url"]).components(separatedBy: "$$$")
        var lines: [VODLine] = []
        for (index, group) in groups.enumerated() {
            let name = index < names.count ? names[index] : ""
            if excluded(name) { continue }
            let episodes = group.split(separator: "#").enumerated().compactMap { n, token -> VODEpisode? in
                let parts = token.split(separator: "$", maxSplits: 1, omittingEmptySubsequences: false)
                let value = String(parts.last ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                let title = parts.count == 2 ? String(parts[0]) : "第 \(n + 1) 集"
                guard !value.isEmpty, !excluded(title), !value.lowercased().contains(".m3u?"),
                      !value.lowercased().hasSuffix(".m3u") else { return nil }
                return VODEpisode(id: n, name: title.isEmpty ? "第 \(n + 1) 集" : title, value: value)
            }
            if !episodes.isEmpty { lines.append(VODLine(id: index, name: name, episodes: episodes)) }
        }
        guard !lines.isEmpty else { throw VODError.message("该条目没有可用的点播线路。") }
        let summary = string(row["vod_content"]).replacingOccurrences(of: "<[^>]+>", with: " ", options: .regularExpression)
        return VODDetail(summary: summary.replacingOccurrences(of: "&amp;", with: "&")
            .trimmingCharacters(in: .whitespacesAndNewlines), lines: lines)
    }

    static func detail(_ site: BoxSite, item: VODTitle) async throws -> VODDetail {
        let root = try object(await download(request(site, .detail(item.key))))
        guard let row = (root["list"] as? [BoxJSON])?.first(where: { string($0["vod_id"]) == item.key }) else {
            throw VODError.message("当前站点找不到该影片。")
        }
        return try detail(row)
    }

    static func resolve(_ site: BoxSite, line: VODLine, episode: VODEpisode) async throws -> URL {
        if site.type != 4, let direct = url(episode.value) { return direct }
        if site.type == 4 {
            let root = try object(await download(request(site, .play(line.name, episode.value))))
            guard string(root["parse"]) != "1", string(root["jx"]) != "1" else {
                throw VODError.message("这条线路需要外部解析，请选择其他线路。")
            }
            let values = root["url"] as? [String] ?? [string(root["url"])]
            if let address = values.compactMap({ url($0) }).first { return address }
        }
        throw VODError.message("此线路未提供可直接播放的地址。")
    }
}
