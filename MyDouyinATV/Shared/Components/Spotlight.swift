import SwiftUI

struct Spotlight: View {
    let show: HongguoSeries?
    @EnvironmentObject private var library: LibraryStore

    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            if let show {
                Label("红果短剧 · 热播榜", systemImage: Platform.hongguo.icon)
                    .foregroundStyle(Platform.hongguo.tint)
                Text(show.title).font(.system(size: 76, weight: .heavy)).lineLimit(2)
                Text(show.description ?? "").lineLimit(2).foregroundStyle(.secondary)
                HStack(spacing: 32) {
                    NavigationLink("查看详情") { HongguoDetailView(show: show) }
                    Button(library.hongguo.contains { $0.id == show.id } ? "取消追剧" : "加入追剧") {
                        library.toggleHongguo(show)
                    }
                }
            } else {
                Text("MyDouyinATV").font(.largeTitle.bold())
                NavigationLink("浏览红果短剧") { HongguoView() }
            }
        }
        .frame(maxWidth: 810, alignment: .leading)
        .frame(maxWidth: .infinity, minHeight: 530, alignment: .bottomLeading)
        .background {
            GeometryReader { bounds in
                ZStack {
                    Image("renren-2.jpg").resizable().scaledToFill()
                    AsyncImage(url: show?.coverURL) { image in
                        image.resizable().scaledToFill()
                    } placeholder: { Color.clear }
                }
                .frame(width: bounds.size.width, height: bounds.size.height)
                .clipped()
                .overlay(LinearGradient(colors: [.black.opacity(0.92), .black.opacity(0.58), .clear],
                                        startPoint: .leading, endPoint: .trailing))
                .overlay(LinearGradient(colors: [.clear, .black], startPoint: .center, endPoint: .bottom))
            }
            .padding(.horizontal, -110).padding(.top, -200).padding(.bottom, -100)
        }
        .focusSection()
    }
}
