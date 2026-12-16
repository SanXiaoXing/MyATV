import Foundation

@main
enum HongguoChecks {
    static func main() throws {
        let html = #"""
        <script>_ROUTER_DATA = {"loaderData":{"layout":null,"rank_hot-drama/page":{"content":{"pagination":{"pageNum":1,"totalPages":5},"rankList":[
          {"seriesId":"7710000000000000001","title":"山海","tags":["旅行"],"cover":"https://p3-novel.byteimg.com/cover","episodeCount":80,"episodeVids":["one","v1_2-x","hidden"],"openEpisodeCount":2,"playHref":"/player/7710000000000000001"},
          {"seriesId":"42","title":"付费","cover":"","isPaid":true,"episodeCount":2,"episodeVids":["one"],"openEpisodeCount":1,"playHref":"/player/42"},
          {"seriesId":"43","title":"异常链接","cover":"http://other.example/","episodeCount":3,"episodeVids":["../bad"],"openEpisodeCount":1,"playHref":"/player/43"}
        ]}}},"errors":null};</script>
        """#
        let data = Data(html.utf8)
        let page = try HongguoPage.decode(data, rank: .hot, page: 1)
        let show = page.rankList[0]
        precondition(page.pagination.totalPages == 5 && show.id == "7710000000000000001")
        precondition(show.matches("旅行") && show.matches("山") && !show.matches("未命中"))
        precondition(show.episodes.map(\.id) == [1, 2])
        precondition(show.episodes[0].url.absoluteString == "https://hongguoduanju.com/player/7710000000000000001")
        precondition(show.episodes[1].url.lastPathComponent == "v1_2-x")
        let first = show.episodes[0]
        let second = show.episodes[1]
        precondition(first.previewURL?.path == "/video/public/one/360p.mp4")
        precondition(HongguoProgress.next(after: first, in: show)?.videoID == second.videoID)
        precondition(HongguoProgress.next(after: second, in: show) == nil)
        let record = HongguoProgress(show: show, videoID: second.videoID, seconds: 65, duration: 120)
        let persisted = try JSONEncoder().encode(record)
        let progress = try JSONDecoder().decode(HongguoProgress.self, from: persisted)
        precondition(progress.label == "第 2 集 · 01:05")
        precondition(progress.episode(in: show)?.videoID == second.videoID)
        precondition(progress.episode(in: page.rankList[1]) == nil)
        precondition(HongguoProgress.resume(seconds: 65, duration: 120) == 65)
        precondition(HongguoProgress.resume(seconds: 120, duration: 120) == 0)
        precondition(HongguoProgress.resume(seconds: .nan, duration: 120) == 0)
        precondition(page.rankList[1].episodes.isEmpty)
        precondition(page.rankList[2].episodes.isEmpty && page.rankList[2].coverURL == nil)
        let encoded = try JSONEncoder().encode(page.rankList)
        let restored = try JSONDecoder().decode([HongguoSeries].self, from: encoded)
        precondition(restored.map(\.id) == page.rankList.map(\.id))
        for (body, rank, number) in [(data, HongguoRank.ai, 1), (data, .hot, 2), (Data(), .hot, 1)] {
            do {
                _ = try HongguoPage.decode(body, rank: rank, page: number)
                preconditionFailure("错误榜单或页码应当拒绝")
            } catch HongguoError.badPage {}
        }
        print("Hongguo checks passed")
    }
}
