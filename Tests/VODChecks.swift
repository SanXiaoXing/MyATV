import Foundation

@main
enum VODChecks {
    static func main() throws {
        let config = Data(#"""
        {"sites":[
          {"key":"xml","type":0,"api":"https://video.example/xml"},
          {"key":"json","type":"1","api":"./cms"},
          {"key":"t4","type":4,"api":"https://video.example/t4?site=6","ext":"abc"},
          {"key":"jar","type":3,"api":"csp_Spider"},
          {"key":"IPTV","type":1,"api":"https://video.example/live.m3u"},
          {"name":"哔哩哔哩","type":1,"api":"https://video.example/other"}
        ],"lives":[{"url":"https://video.example/live.m3u"}]}
        """#.utf8)
        let sub = try TVBoxClient.subscription(config, source: URL(string: "https://video.example/sub.json"), id: "main")
        precondition(sub.sites.map(\.type) == [0, 1, 4] && sub.skipped == 1)
        precondition(sub.sites[1].api.absoluteString == "https://video.example/cms")
        let previous = try JSONEncoder().encode(sub)
        let restored = try JSONDecoder().decode(BoxSubscription.self, from: previous)
        precondition(restored.sites == sub.sites)
        for bad in ["{}", #"{"sites":[{"type":3,"key":"T3"}]}"#, #"{"sites":[{"key":"x","api":"file:///tmp/test","type":1}]}"#] {
            do {
                _ = try TVBoxClient.subscription(Data(bad.utf8), source: nil, id: "new")
                preconditionFailure("错误配置应拒绝")
            } catch VODError.message {}
        }
        let xml = Data("""
        <rss><class><ty id="1">电影</ty><ty id="2">直播</ty></class><list pagecount="3">
        <video><id>7</id><name>样例</name><pic>/cover.jpg</pic><des><![CDATA[<p>说明</p>]]></des>
        <dl><dd flag="A"><![CDATA[首集$https://video.example/a.mp4#第二集$https://video.example/b.mp4]]></dd></dl>
        </video></list></rss>
        """.utf8)
        let root = try TVBoxClient.object(xml)
        for action in [BoxAction.search("test"), .category("1"), .detail("7")] {
            let request = try TVBoxClient.request(sub.sites[0], action)
            precondition(request.query?.contains("ac=videolist") == true)
        }
        let page = try TVBoxClient.decode(root, site: sub.sites[0], page: 1)
        precondition(page.categories.count == 1 && page.more && page.items[0].key == "7")
        let row = (root["list"] as! [BoxJSON])[0]
        let info = try TVBoxClient.detail(row)
        precondition(info.lines.first?.episodes.count == 2 && info.summary == "说明")
        let json = Data(#"{"class":[{"type_id":1,"type_name":"剧集"}],"list":[{"vod_id":7,"vod_name":"同名"},{"vod_id":7,"vod_name":"重复"},{"vod_id":8,"vod_name":"电视直播"}]}"#.utf8)
        let parsed = try TVBoxClient.decode(TVBoxClient.object(json), site: sub.sites[1], page: 1)
        precondition(parsed.items.count == 1 && parsed.items[0].id != page.items[0].id)
        let lines = try TVBoxClient.detail(["vod_play_from":"A$$$B","vod_play_url":"第一集$a#第二集$b$$$第一集$c"])
        let record = VODRecord(item: page.items[0], line: "B", lineID: 1, index: 0, episodeName: "第一集", seconds: 40)
        precondition(record.locate(in: lines)?.1.value == "c")
        precondition(record.locate(in: info) == nil)
        let route = lines.lines[0]
        precondition(route.next(after: route.episodes[0])?.value == "b")
        precondition(route.next(after: route.episodes[1]) == nil)
        let t4 = sub.sites[2]
        let search = try TVBoxClient.request(t4, .search("飞行 A+B"))
        let query = URLComponents(url: search, resolvingAgainstBaseURL: false)!.queryItems!
        precondition(query.contains(URLQueryItem(name: "wd", value: "飞行 A+B")))
        precondition(query.contains(URLQueryItem(name: "site", value: "6")))
        precondition(query.contains(URLQueryItem(name: "extend", value: "abc")))
        let play = try TVBoxClient.request(t4, .play("B", "id123"))
        precondition(play.query?.contains("play=id123") == true)
        print("VOD checks passed")
    }
}
