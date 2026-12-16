import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

final class DouyinClient: NSObject, URLSessionTaskDelegate, @unchecked Sendable {
    // Each login attempt has its own in-memory cookie store. No credentials go to AVPlayer.
    let session: URLSession

    override init() {
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 15
        config.timeoutIntervalForResource = 25
        config.urlCache = nil
        session = URLSession(configuration: config)
        super.init()
    }

    static func allowed(_ url: URL) -> Bool {
        guard url.scheme == "https", url.user == nil, url.password == nil,
              url.port == nil || url.port == 443, let host = url.host?.lowercased() else { return false }
        return host == "douyin.com" || host.hasSuffix(".douyin.com")
    }

    func urlSession(_ session: URLSession, task: URLSessionTask,
                    willPerformHTTPRedirection response: HTTPURLResponse,
                    newRequest request: URLRequest,
                    completionHandler: @escaping @Sendable (URLRequest?) -> Void) {
        completionHandler(request.url.map(Self.allowed) == true ? request : nil)
    }

    func fetch(_ request: URLRequest) async throws -> Data {
        guard request.url.map(Self.allowed) == true else { throw DouyinError.unavailable }
        let (data, response) = try await session.data(for: request, delegate: self)
        guard let http = response as? HTTPURLResponse else { throw DouyinError.unavailable }
        if http.statusCode == 401 { throw DouyinError.signIn }
        guard (200...299).contains(http.statusCode) else { throw DouyinError.rejected(http.statusCode) }
        return data
    }

    static func request(_ path: String, _ params: [String: String], sso: Bool = false) throws -> URLRequest {
        var parts = URLComponents()
        parts.scheme = "https"
        parts.host = sso ? "sso.douyin.com" : "www.douyin.com"
        parts.path = sso ? path : "/aweme/v1/web/" + path + "/"
        var query = ["aid": "6383", "device_platform": sso ? "web_app" : "webapp"]
        if !sso { query["channel"] = "channel_pc_web" }
        query.merge(params) { _, new in new }
        parts.queryItems = query.sorted { $0.key < $1.key }.map { URLQueryItem(name: $0.key, value: $0.value) }
        parts.percentEncodedQuery = parts.percentEncodedQuery?.replacingOccurrences(of: "+", with: "%2B")
        guard let url = parts.url else { throw DouyinError.unavailable }
        var request = URLRequest(url: url)
        request.setValue("https://www.douyin.com/", forHTTPHeaderField: "Referer")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        return request
    }

    static func pageRequest(_ source: DouyinSource, cursor: Int) throws -> URLRequest {
        switch source {
        case .feed:
            return try request("tab/feed", ["count": "10", "refresh_index": String(cursor + 1),
                "video_type_select": "1", "aweme_pc_rec_raw_data": "{}", "pull_type": "0"])
        case .videos(let word), .users(let word):
            let users = source == .users(word)
            return try request(users ? "discover/search" : "search/item", [
                "search_channel": users ? "aweme_user_web" : "aweme_video_web",
                "keyword": word, "offset": String(cursor), "count": "10",
                "search_source": "normal_search", "query_correct_type": "1", "is_filter_search": "0"])
        case .posts(let id):
            return try request("aweme/post", ["sec_user_id": id, "max_cursor": String(cursor),
                "count": "18", "locate_query": "false", "need_time_list": "1"])
        case .following(let id):
            return try request("user/following/list", ["sec_user_id": id, "offset": String(cursor),
                "count": "20", "source_type": "4", "min_time": "0", "max_time": "0"])
        case .saved:
            var request = try request("aweme/listcollection", ["publish_video_strategy_type": "2"])
            request.httpMethod = "POST"
            request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
            request.httpBody = Data("count=10&cursor=\(cursor)".utf8)
            return request
        }
    }

    func page(_ source: DouyinSource, cursor: Int) async throws -> DouyinPage {
        let data = try await fetch(Self.pageRequest(source, cursor: cursor))
        return try DouyinPage.parse(data, source: source, cursor: cursor)
    }

    func profile() async throws -> DouyinAuthor {
        let data = try await fetch(Self.request("user/profile/self", [:]))
        let json = try DouyinPage.object(data)
        guard let user = DouyinPage.author(json["user"]) else { throw DouyinError.signIn }
        return user
    }
}
