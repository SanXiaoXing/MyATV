import AVKit
import Combine
import AVFoundation
import SwiftUI

struct HongguoPlayer: View {
    let show: HongguoSeries
    @State private var request: HongguoPlaybackRequest
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var library: LibraryStore
    @AppStorage("hongguo.autoplay") private var autoplay = true

    init(show: HongguoSeries, request: HongguoPlaybackRequest) {
        self.show = show
        _request = State(initialValue: request)
    }

    var body: some View {
        let current = request
        HongguoEpisodePlayer(show: show, request: current) {
            guard request.id == current.id else { return }
            let next = HongguoProgress.next(after: current.episode, in: show)
            if !current.preview { library.saveProgress(show, next) }
            if let next, autoplay && !current.preview {
                request = .init(episode: next)
            } else {
                dismiss()
            }
        }
        .id(current.id)
    }
}

private struct HongguoEpisodePlayer: View {
    let show: HongguoSeries
    let request: HongguoPlaybackRequest
    let onEnd: () -> Void
    @EnvironmentObject private var library: LibraryStore
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.dismiss) private var dismiss
    @StateObject private var web = SiteWebSession()
    @State private var player = AVPlayer()
    @State private var native = false
    @State private var attempted = false
    @State private var failed = false
    @State private var ready = false
    @State private var active = false
    @State private var finished = false
    @State private var seconds: Double = 0
    @State private var duration: Double = 0
    @State private var lastSave = Date.distantPast
    @State private var wasPaused = true
    @State private var started = Date()
    @State private var expectedLength: Double = 0
    @State private var reloadID = UUID()
    private let tick = Timer.publish(every: 0.5, on: .main, in: .common).autoconnect()

    var body: some View {
        Group {
            if failed {
                VStack(spacing: 30) {
                    Text("试看片段暂时无法播放")
                    Button("重试") { playPreview() }
                    Button("返回") { dismiss() }
                }
            } else if native {
                VideoPlayer(player: player)
                    .ignoresSafeArea()
                    .overlay(alignment: .topLeading) {
                        if request.preview {
                            Text("第 \(request.episode.id) 集 · 试看").font(.caption)
                                .padding(12).background(.black.opacity(0.7), in: Capsule()).padding(44)
                        }
                    }
            } else if request.preview {
                ProgressView("加载试看")
            } else {
                SiteBrowser(page: .hongguo(request.episode.url), session: web) {
                    save()
                    reloadID = UUID()
                }
                .id(reloadID)
                .onPlayPauseCommand { web.controlEpisode() }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.black.ignoresSafeArea())
        .onAppear {
            active = true
            if request.preview && !native && !failed { playPreview() }
        }
        .onReceive(tick) { _ in update() }
        .onReceive(NotificationCenter.default.publisher(for: .AVPlayerItemDidPlayToEndTime)) { note in
            if let item = note.object as? AVPlayerItem, item === player.currentItem { complete() }
        }
        .onReceive(NotificationCenter.default.publisher(for: .AVPlayerItemFailedToPlayToEndTime)) { note in
            if let item = note.object as? AVPlayerItem, item === player.currentItem { fallback() }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase != .active {
                save()
                player.pause()
                web.controlEpisode(pauseOnly: true)
            }
        }
        .onDisappear {
            active = false
            save()
            player.pause()
            player.replaceCurrentItem(with: nil)
            web.close()
        }
    }

    private func playPreview() {
        guard let url = request.episode.previewURL else { failed = true; return }
        startNative(url)
    }

    private func startNative(_ url: URL) {
        attempted = true
        started = Date()
        failed = false
        ready = false
        web.close()
        player.replaceCurrentItem(with: AVPlayerItem(url: url))
        native = true
    }

    private func fallback() {
        save()
        player.pause()
        player.replaceCurrentItem(with: nil)
        ready = false
        failed = request.preview
        native = false
    }

    private func update() {
        guard active, !finished, !failed, scenePhase == .active else { return }
        if !native {
            web.pollEpisode(request.episode, resume: seconds > 0 ? seconds : request.seconds,
                            preferNative: !attempted) { source, time, length, paused, ended in
                guard active, !native, !finished, scenePhase == .active else { return }
                if ended { complete(); return }
                if !attempted, let url = URL(string: source), url.scheme == "https",
                   url.host != nil, url.user == nil, url.password == nil {
                    expectedLength = length
                    startNative(url)
                    return
                }
                track(time, length, paused)
            }
            return
        }

        guard let item = player.currentItem else { return }
        if item.status == .failed || (!ready && Date().timeIntervalSince(started) > 20) {
            fallback()
            return
        }
        guard item.status == .readyToPlay else { return }
        let length = item.duration.seconds
        if !ready {
            guard length.isFinite, length > 0 else { return }
            if !request.preview && length + 2 < expectedLength {
                fallback()
                return
            }
            ready = true
            let start = HongguoProgress.resume(seconds: request.seconds, duration: length)
            if start > 0 {
                player.seek(to: CMTime(seconds: start, preferredTimescale: 600),
                            toleranceBefore: .zero, toleranceAfter: .zero)
            }
            player.play()
        } else {
            track(player.currentTime().seconds, length, player.timeControlStatus == .paused)
        }
    }

    private func track(_ time: Double, _ length: Double, _ paused: Bool) {
        guard !request.preview, time.isFinite, length.isFinite, time > 0, time < length else { return }
        let changed = abs(time - seconds) > 0.1
        seconds = time
        duration = length
        if changed && (Date().timeIntervalSince(lastSave) >= 5 || paused || wasPaused) { save() }
        wasPaused = paused
    }

    private func save() {
        guard !finished, !request.preview, duration > 0 else { return }
        if native && ready {
            let time = player.currentTime().seconds
            if time.isFinite && time > 0 && time < duration { seconds = time }
        }
        library.saveProgress(show, request.episode, seconds: seconds, duration: duration)
        lastSave = Date()
    }

    private func complete() {
        guard active, !finished, !failed else { return }
        finished = true
        player.pause()
        web.close()
        onEnd()
    }
}
