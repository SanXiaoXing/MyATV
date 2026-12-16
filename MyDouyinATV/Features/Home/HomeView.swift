import SwiftUI

struct HomeView: View {
    @EnvironmentObject private var vod: VODStore
    @EnvironmentObject private var hongguo: HongguoStore

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 38) {
                Spotlight(show: hongguo[.hot].items.first)
                HongguoContinueShelf()
                if !vod.recent.isEmpty {
                    Text("影视续看").font(.headline)
                    VODShelf(items: vod.recent.map(\.item), resume: true)
                }
                DouyinResults(source: .feed, title: "抖音", home: true)
                HongguoRanking(rank: .hot, home: true)
                HStack {
                    Label("人人视频", systemImage: "film").font(.headline)
                    Spacer()
                    NavigationLink(vod.recommendations.isEmpty ? "浏览频道" : "全部") { RenrenView() }
                }
                if !vod.recommendations.isEmpty { VODShelf(items: vod.recommendations) }
                TVBoxView(home: true)
            }
            .padding(.bottom, 80)
        }
        .scrollClipDisabled()
        .background(Color.black.ignoresSafeArea())
    }
}
