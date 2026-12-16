import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var library: LibraryStore
    @EnvironmentObject private var vod: VODStore
    @AppStorage("vod.autoplay") private var vodAutoplay = true
    @State private var confirmClear = false
    @State private var confirmProgress = false
    @AppStorage("hongguo.autoplay") private var autoplay = true

    var body: some View {
        HStack(spacing: 110) {
            VStack(alignment: .leading, spacing: 38) {
                Image(systemName: "gearshape").font(.system(size: 94))
                Text("MyDouyinATV  ·  0.1.0").font(.callout)
                Text("抖音、红果、人人视频与 TVBox 点播")
                    .font(.callout).foregroundStyle(.secondary)
            }
            .frame(width: 560, alignment: .leading)
            List {
                Section("账号") {
                    NavigationLink("抖音账号") { DouyinAccountView() }
                }
                Section("影视") {
                    Toggle("红果自动播放下一集", isOn: $autoplay)
                    Toggle("人人视频与 TVBox 自动连播", isOn: $vodAutoplay)
                    NavigationLink {
                        SubscriptionView()
                    } label: {
                        Label("TVBox 订阅管理", systemImage: "tv")
                    }
                }
                Section("本机资料库") {
                    Button { confirmProgress = true } label: {
                        Label("清空全部观看进度", systemImage: "clock.arrow.circlepath")
                    }
                    .disabled(library.recentHongguo.isEmpty && vod.recent.isEmpty)
                    .alert("清空全部观看进度？", isPresented: $confirmProgress) {
                        Button("取消", role: .cancel) {}
                        Button("清空", role: .destructive) { library.clearProgress(); vod.clearRecent() }
                    }
                    Button { confirmClear = true } label: {
                        Label("清空追剧记录", systemImage: "trash")
                    }
                    .disabled(vod.saved.isEmpty && library.hongguo.isEmpty)
                }
            }
        }
        .background {
            LinearGradient(colors: [.indigo.opacity(0.32), .black], startPoint: .topLeading,
                           endPoint: .bottomTrailing).ignoresSafeArea()
        }
        .alert("清空全部追剧记录？", isPresented: $confirmClear) {
            Button("取消", role: .cancel) {}
            Button("清空", role: .destructive) { library.clear(); vod.clearSaved() }
        }
    }
}
