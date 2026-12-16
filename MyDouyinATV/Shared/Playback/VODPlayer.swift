import AVKit
import Combine
import SwiftUI

struct VODPlayer: View {
    let item: VODTitle
    @State private var start: VODStart
    @EnvironmentObject private var vod: VODStore
    @AppStorage("vod.autoplay") private var autoplay = true
    @Environment(\.dismiss) private var dismiss

    init(item: VODTitle, start: VODStart) {
        self.item = item
        _start = State(initialValue: start)
    }

    var body: some View {
        let current = start
        VODEpisodePlayer(item: item, start: current) {
            guard start.id == current.id else { return }
            let next = current.line.episodes.first { $0.id == current.episode.id + 1 }
            vod.update(item, line: current.line, episode: next)
            if autoplay, let next {
                start = VODStart(line: current.line, episode: next, seconds: 0)
            } else { dismiss() }
        }.id(current.id)
    }
}

private struct VODEpisodePlayer: View {
    let item: VODTitle
    let start: VODStart
    let ended: () -> Void
    @EnvironmentObject private var vod: VODStore
    @EnvironmentObject private var box: BoxStore
    @Environment(\.scenePhase) private var phase
    @Environment(\.dismiss) private var dismiss
    @State private var player = AVPlayer()
    @State private var error: String?
    @State private var revision = UUID()
    @State private var ready = false
    @State private var attached = false
    @State private var finished = false
    @State private var elapsed: Double = 0
    @State private var saved: Double = 0
    @State private var loadingSince = Date()
    @State private var website = false
    @State private var active = true
    private let tick = Timer.publish(every: 0.5, on: .main, in: .common).autoconnect()

    var body: some View {
        ZStack {
            Color.black
            if let error {
                VStack(spacing: 36) {
                    Text(error).font(.callout)
                    HStack {
                        Button("重试") { retry() }
                        if item.isRenren { Button("官网播放") { website = true } }
                        Button("返回选集") { dismiss() }
                    }
                }
            } else if attached {
                VideoPlayer(player: player).ignoresSafeArea()
            } else {
                ProgressView(item.title + " · " + start.episode.name)
            }
        }
        .background {
            if item.isRenren && error == nil && !attached,
               let url = RenrenCatalog.page(item, episode: start.episode.id) {
                RenrenReader(url: url, script: """
                (() => {
                  if ((new URL(location.href).searchParams.get('episodeNo') || '1') !== '\(start.episode.id)') return '';
                  const video = document.querySelector('video');
                  if (!video || video.mediaKeys || !video.currentSrc.startsWith('https:') || !video.duration) return '';
                  video.pause();
                  return video.currentSrc;
                })()
                """) { value in
                    guard let url = TVBoxClient.url(value), url.scheme == "https" else { return false }
                    prepare(url)
                    return true
                } failure: { error = $0 }
                .id(revision)
            }
        }
        .task(id: revision) {
            guard !item.isRenren && player.currentItem == nil else { return }
            guard let site = box.site(item.site) else { error = "找不到对应站点。"; return }
            do {
                let url = try await TVBoxClient.resolve(site, line: start.line, episode: start.episode)
                try Task.checkCancellation()
                prepare(url)
            } catch where !Task.isCancelled { self.error = error.localizedDescription }
            catch {}
        }
        .onReceive(tick) { _ in
            guard active && !finished && phase == .active, let media = player.currentItem else { return }
            if media.status == .failed || (!ready && Date().timeIntervalSince(loadingSince) > 25) {
                fail()
            } else if media.status == .readyToPlay && !ready {
                ready = true
                let position = elapsed > 0 ? elapsed : start.seconds
                if position > 0 && position < media.duration.seconds {
                    player.seek(to: CMTime(seconds: position, preferredTimescale: 600),
                                toleranceBefore: .zero, toleranceAfter: .zero)
                }
                player.play()
            } else if ready {
                checkpoint(force: player.timeControlStatus == .paused)
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .AVPlayerItemDidPlayToEndTime)) { note in
            guard active && !finished, let media = note.object as? AVPlayerItem, media === player.currentItem else { return }
            finished = true
            player.pause()
            ended()
        }
        .onReceive(NotificationCenter.default.publisher(for: .AVPlayerItemFailedToPlayToEndTime)) { note in
            if let media = note.object as? AVPlayerItem, media === player.currentItem { fail() }
        }
        .onChange(of: phase) { _, value in
            if value != .active { player.pause(); checkpoint(force: true) }
        }
        .onAppear { active = true }
        .onDisappear {
            active = false
            player.pause()
            checkpoint(force: true)
            player.replaceCurrentItem(with: nil)
        }
        .fullScreenCover(isPresented: $website) {
            if let url = RenrenCatalog.page(item, episode: start.episode.id) {
                SiteBrowser(page: .renren(url))
            }
        }
    }

    private func prepare(_ url: URL) {
        guard active, !finished, player.currentItem == nil else { return }
        loadingSince = Date()
        player.replaceCurrentItem(with: AVPlayerItem(url: url))
        attached = true
    }

    private func checkpoint(force: Bool) {
        let time = player.currentTime().seconds
        guard !finished, ready, time.isFinite, time > 0 else { return }
        elapsed = time
        if abs(saved - time) > 0.05 && (force || saved == 0 || abs(saved - time) >= 5) {
            vod.update(item, line: start.line, episode: start.episode, seconds: time)
            saved = time
        }
    }

    private func fail() {
        checkpoint(force: true)
        player.pause()
        player.replaceCurrentItem(with: nil)
        ready = false
        attached = false
        error = "暂时无法原生播放，请重试或返回选择其他线路。"
    }

    private func retry() {
        error = nil
        revision = UUID()
    }
}
