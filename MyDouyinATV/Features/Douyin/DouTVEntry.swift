import DouTV
import SwiftUI

struct DouTVEntry: View {
    let title: String
    let destination: DouTVDestination
    @State private var presented = false

    init(_ title: String, _ destination: DouTVDestination = .recommended) {
        self.title = title
        self.destination = destination
    }

    var body: some View {
        Button(title) { presented = true }
            .fullScreenCover(isPresented: $presented) {
                DouTVScreen(destination)
            }
    }
}

struct DouTVShelf: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            Label("抖音", systemImage: Platform.douyin.icon).font(.headline)
            HStack(spacing: 32) {
                DouTVEntry("推荐")
                DouTVEntry("关注", .following)
                DouTVEntry("直播", .live)
                DouTVEntry("搜索", .search)
                DouTVEntry("消息", .messages)
                DouTVEntry("我的抖音", .profile)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .focusSection()
    }
}
