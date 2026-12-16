import SwiftUI

@main
struct MyDouyinATVApp: App {
    @StateObject private var library = LibraryStore()
    @StateObject private var douyin = DouyinAccount()
    @StateObject private var hongguo = HongguoStore()
    @StateObject private var box = BoxStore()
    @StateObject private var vod = VODStore()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(library)
                .environmentObject(douyin)
                .environmentObject(hongguo)
                .environmentObject(box)
                .environmentObject(vod)
                .task { await douyin.restore() }
                .preferredColorScheme(.dark)
        }
    }
}
