import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

struct DouyinTrends: Decodable {
    struct Topic: Decodable, Identifiable {
        let word: String
        let heat: Int
        var id: String { word }

        enum CodingKeys: String, CodingKey {
            case word
            case heat = "hot_value"
        }
    }

    let updated: String?
    let topics: [Topic]

    enum CodingKeys: String, CodingKey {
        case updated = "active_time"
        case topics = "word_list"
        case code = "status_code"
    }

    init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        let code = try values.decode(Int.self, forKey: .code)
        guard code == 0 else { throw DouyinError.rejected(code) }
        updated = try values.decodeIfPresent(String.self, forKey: .updated)
        let rows = try values.decode([Topic].self, forKey: .topics)
        var seen = Set<String>()
        topics = rows.filter {
            !$0.word.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
            !$0.word.contains("直播") && !$0.word.contains("开播") && seen.insert($0.word).inserted
        }
    }

    static func fetch() async throws -> DouyinTrends {
        guard let url = URL(string: "https://www.iesdouyin.com/web/api/v2/hotsearch/billboard/word/") else {
            throw DouyinError.unavailable
        }
        // Public rankings never receive the user's signed-in session.
        let config = URLSessionConfiguration.ephemeral
        config.httpCookieStorage = nil
        config.urlCredentialStorage = nil
        config.timeoutIntervalForResource = 12
        let session = URLSession(configuration: config)
        defer { session.finishTasksAndInvalidate() }
        let (data, response) = try await session.data(from: url)
        guard let http = response as? HTTPURLResponse, http.statusCode == 200,
              http.url?.host == url.host, http.url?.scheme == "https" else {
            throw DouyinError.unavailable
        }
        do { return try JSONDecoder().decode(Self.self, from: data) }
        catch is DecodingError { throw DouyinError.unavailable }
    }
}
