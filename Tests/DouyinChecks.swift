import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

@main
enum DouyinChecks {
    static func main() throws {
        let author: DouyinJSON = ["sec_uid": "abc", "nickname": "测试作者"]
        let media: DouyinJSON = ["play_addr": ["url_list": [
            "https://media.example/one", "https://media.example/one", "file:///private/video"
        ]], "bit_rate": [["play_addr": ["url_list": ["https://media.example/two"]]]]]
        let video: DouyinJSON = ["aweme_id": "42", "video": media, "author": author]
        func parse(_ body: DouyinJSON, _ source: DouyinSource) throws -> DouyinPage {
            try DouyinPage.parse(JSONSerialization.data(withJSONObject: body), source: source, cursor: 0)
        }
        let live = video.merging(["aweme_id": "43", "cell_room": ["rawdata": "room"]]) { _, new in new }
        let pictures = video.merging(["aweme_id": "44", "aweme_type": 68]) { _, new in new }
        var feed = try parse(["aweme_list": [video, live, pictures, video]], .feed)
        precondition(feed.videos.map(\.id) == ["42"] && feed.next == 1)
        precondition(feed.videos.first?.author?.name == "测试作者")
        precondition(feed.videos.first?.sources.map(\.host) == ["media.example", "media.example"])
        let result = try parse(["data": [["aweme_info": video], ["aweme_list": [video]]],
                                "has_more": 1], .videos("猫"))
        feed.append(result)
        precondition(result.videos.count == 1 && feed.videos.count == 1 && feed.next == 2)
        let users = try parse(["user_list": [["user_info": author]]], .users("猫"))
        precondition(users.authors.first?.id == "abc")
        let followed = try parse(["followings": [author], "has_more": true], .following("me"))
        precondition(followed.authors.count == 1 && followed.next == 1)
        let posts = try parse(["aweme_list": [video], "max_cursor": 1234, "has_more": 1], .posts("abc"))
        precondition(posts.next == 1234)
        let saved = try parse(["aweme_list": [video], "cursor": 10, "has_more": 1], .saved)
        precondition(saved.next == 10)
        let empty = try parse(["aweme_list": []], .feed)
        precondition(empty.next == nil)
        do {
            _ = try parse(["status_code": 2483], .videos("旅行"))
            preconditionFailure("必须要求登录")
        } catch DouyinError.signIn {}
        do {
            _ = try DouyinPage.parse(Data(), source: .feed, cursor: 0)
            preconditionFailure("空响应不能视为零条记录")
        } catch DouyinError.unavailable {}
        do {
            _ = try DouyinPage.object(Data("  \n<html><body></body></html>".utf8))
            preconditionFailure("网页响应不可作为扫码授权")
        } catch DouyinError.webPage {}
        let ranking = Data(#"{"status_code":0,"word_list":[{"word":"旅行","hot_value":123},{"word":"旅行","hot_value":23},{"word":"直播","hot_value":12},{"word":"摄影","hot_value":1}]}"#.utf8)
        let trends = try JSONDecoder().decode(DouyinTrends.self, from: ranking)
        precondition(trends.topics.map(\.word) == ["旅行", "摄影"])
        precondition(trends.topics.first?.heat == 123)
        let search = try DouyinClient.pageRequest(.videos("A+B & 猫"), cursor: 5)
        let query = URLComponents(url: search.url!, resolvingAgainstBaseURL: false)!.queryItems!
        precondition(query.contains(URLQueryItem(name: "keyword", value: "A+B & 猫")))
        precondition(query.contains(URLQueryItem(name: "offset", value: "5")))
        let request = try DouyinClient.pageRequest(.saved, cursor: 20)
        precondition(request.httpMethod == "POST" && request.httpBody == Data("count=10&cursor=20".utf8))
        precondition(DouyinClient.allowed(URL(string: "https://www.douyin.com/")!))
        for invalid in ["http://douyin.com/", "https://douyin.com.example.org/", "https://example.org@douyin.com/"] {
            precondition(!DouyinClient.allowed(URL(string: invalid)!))
        }
        print("Douyin checks passed")
    }
}
