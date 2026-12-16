import SwiftUI

struct LibraryView: View {
    @EnvironmentObject private var library: LibraryStore
    @EnvironmentObject private var vod: VODStore

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 42) {
                PageTitle(title: "我的追剧", subtitle: "追剧和观看进度保存在当前 Apple TV")
                NavigationLink("抖音账号") { DouyinAccountView() }
                if !library.hongguo.isEmpty {
                    Text("红果短剧").font(.headline)
                    HongguoShelf(items: library.hongguo)
                }
                if !vod.saved.isEmpty {
                    Text("影视追剧").font(.headline)
                    VODShelf(items: vod.saved)
                }
                if vod.saved.isEmpty && library.hongguo.isEmpty {
                    Text("还没有追剧记录").font(.title2.bold())
                    HStack(spacing: 36) {
                        NavigationLink("浏览红果短剧") { HongguoView() }
                        NavigationLink("浏览人人视频") { RenrenView() }
                    }
                }
                HongguoContinueShelf()
                if !vod.recent.isEmpty {
                    Text("影视续看").font(.headline)
                    VODShelf(items: vod.recent.map(\.item), resume: true)
                }
            }.padding(.vertical, 52)
        }
    }
}
