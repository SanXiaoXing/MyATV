import Combine
import UIKit
import SwiftUI
import AVFoundation

private struct DouyinSurface: UIViewRepresentable {
    final class Surface: UIView {
        override class var layerClass: AnyClass { AVPlayerLayer.self }
    }

    let player: AVPlayer

    func makeUIView(context: Context) -> Surface {
        let view = Surface()
        let layer = view.layer as? AVPlayerLayer
        layer?.videoGravity = .resizeAspect
        layer?.player = player
        return view
    }

    func updateUIView(_ uiView: Surface, context: Context) {}
}

@MainActor
private final class DouyinPlayback: ObservableObject {
    let player = AVPlayer()
    @Published var paused = false
    @Published var failed = false
    @Published var loading = false
    private var status: NSKeyValueObservation?
    private var end: NSObjectProtocol?
    private var failure: NSObjectProtocol?

    func play(_ video: DouyinVideo, index: Int = 0) {
        stop()
        failed = !video.sources.indices.contains(index)
        guard !failed else { return }
        paused = false
        loading = true
        let item = AVPlayerItem(url: video.sources[index])
        let retry: () -> Void = { [weak self, weak item] in
            guard let self, let item, self.player.currentItem === item else { return }
            self.play(video, index: index + 1)
        }
        status = item.observe(\.status, options: [.new]) { [weak self] item, _ in
            DispatchQueue.main.async {
                guard let self, self.player.currentItem === item else { return }
                if item.status == .failed { retry() }
                if item.status == .readyToPlay { self.loading = false }
            }
        }
        failure = NotificationCenter.default.addObserver(forName: .AVPlayerItemFailedToPlayToEndTime,
                                                          object: item, queue: .main) { _ in retry() }
        end = NotificationCenter.default.addObserver(forName: .AVPlayerItemDidPlayToEndTime,
                                                      object: item, queue: .main) { [weak self] _ in
            Task { @MainActor in
                guard let self, self.player.currentItem === item else { return }
                self.player.seek(to: .zero)
                if !self.paused { self.player.play() }
            }
        }
        player.replaceCurrentItem(with: item)
        player.play()
    }

    func toggle() {
        paused.toggle()
        if paused { player.pause() } else { player.play() }
    }

    func stop() {
        status = nil
        if let end { NotificationCenter.default.removeObserver(end) }
        if let failure { NotificationCenter.default.removeObserver(failure) }
        end = nil
        failure = nil
        player.pause()
        player.replaceCurrentItem(with: nil)
        loading = false
    }
}

struct DouyinPlayer: View {
    @ObservedObject var list: DouyinList
    @StateObject private var playback = DouyinPlayback()
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    @State private var current: DouyinVideo
    @State private var controls = false
    @State private var message: String?
    @State private var author: DouyinAuthor?
    @State private var advancing = false
    @State private var movement: Task<Void, Never>?

    init(list: DouyinList, initial: DouyinVideo) {
        self.list = list
        _current = State(initialValue: initial)
    }

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            Color.black
            DouyinSurface(player: playback.player)
            if playback.loading || advancing {
                ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            if playback.paused && !playback.failed {
                Image(systemName: "pause.circle.fill").font(.system(size: 90))
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            VStack(alignment: .leading, spacing: 20) {
                if let user = current.author { Text("@" + user.name).font(.headline) }
                Text(current.title).font(.callout).lineLimit(2)
                if let message { Text(message).font(.caption) }
                if playback.failed { Text("无法播放此作品，可重试或上下切换。") }
                if controls || playback.failed {
                    HStack {
                        if playback.failed {
                            Button("重试") { playback.play(current) }
                        } else {
                            Button(playback.paused ? "继续" : "暂停") { playback.toggle() }
                        }
                        if let user = current.author {
                            Button("作者主页") {
                                if !playback.paused { playback.toggle() }
                                author = user
                            }
                        }
                        Button("退出播放") { dismiss() }
                    }
                }
            }
            .padding(.horizontal, 90).padding(.vertical, 65)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(LinearGradient(colors: [.clear, .black.opacity(0.8)], startPoint: .top, endPoint: .bottom))
        }
        .ignoresSafeArea()
        .focusable(!controls && !playback.failed)
        .onTapGesture { controls = true }
        .onPlayPauseCommand { if !playback.failed { playback.toggle() } }
        .onMoveCommand { direction in
            if direction == .up || direction == .down {
                guard !advancing else { return }
                movement?.cancel()
                movement = Task { await move(direction == .down ? 1 : -1) }
            }
        }
        .onExitCommand {
            if controls { controls = false } else { dismiss() }
        }
        .sheet(item: $author) { user in
            NavigationStack { DouyinAuthorView(author: user) }
        }
        .onAppear { playback.play(current) }
        .onDisappear {
            movement?.cancel()
            playback.stop()
        }
        .onChange(of: scenePhase) { _, phase in
            if phase != .active && !playback.paused { playback.toggle() }
        }
    }

    @MainActor private func move(_ delta: Int) async {
        guard !Task.isCancelled, !advancing,
              let index = list.page.videos.firstIndex(where: { $0.id == current.id }) else { return }
        let target = index + delta
        if target == list.page.videos.count && list.page.next != nil {
            advancing = true
            await list.load()
            advancing = false
            guard !Task.isCancelled, scenePhase == .active else { return }
        }
        guard list.page.videos.indices.contains(target) else {
            message = target < 0 ? "已是第一条" : list.error ?? "暂无更多作品"
            return
        }
        message = nil
        controls = false
        current = list.page.videos[target]
        playback.play(current)
    }
}
