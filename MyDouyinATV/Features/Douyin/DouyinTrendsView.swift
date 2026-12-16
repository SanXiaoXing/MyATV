import SwiftUI

struct DouyinTrendsView: View {
    var onSelect: ((String) -> Void)? = nil
    @State private var trends: DouyinTrends?
    @State private var revision = 0
    @State private var loading = false
    @State private var error: String?

    var body: some View {
        if onSelect == nil {
            ScrollView { ranking.padding(.vertical, 52) }
        } else {
            ranking
        }
    }

    private var ranking: some View {
        VStack(alignment: .leading, spacing: 30) {
            HStack(spacing: 22) {
                Label("抖音热搜", systemImage: "flame.fill").font(.headline)
                if let updated = trends?.updated {
                    Text(updated + " 更新").font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                if loading { ProgressView() }
                Button(error == nil ? "刷新" : "重试") { revision += 1 }.disabled(loading)
            }
            if let error { Text(error).font(.callout) }
            if let topics = trends?.topics {
                if topics.isEmpty { Text("暂无热搜") }
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 44), GridItem(.flexible())], spacing: 28) {
                    ForEach(Array(topics.prefix(onSelect == nil ? topics.count : 10).enumerated()), id: \.element.id) { index, topic in
                        if let onSelect {
                            Button { onSelect(topic.word) } label: { row(topic, rank: index + 1) }
                        } else {
                            NavigationLink {
                                DouyinResults(source: .videos(topic.word), title: topic.word)
                            } label: { row(topic, rank: index + 1) }
                        }
                    }
                }
            }
        }
        .task(id: revision) {
            loading = true
            error = nil
            defer { loading = false }
            do {
                let result = try await DouyinTrends.fetch()
                try Task.checkCancellation()
                trends = result
            } catch where !Task.isCancelled {
                self.error = error.localizedDescription
            } catch {}
        }
    }

    private func row(_ topic: DouyinTrends.Topic, rank: Int) -> some View {
        HStack(spacing: 18) {
            Text(String(rank)).fontWeight(.bold).monospacedDigit().frame(width: 52)
            Text(topic.word).lineLimit(1)
            Spacer()
            Text(topic.heat.formatted()).font(.caption).monospacedDigit()
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("第\(rank)名，\(topic.word)，热度\(topic.heat)")
    }
}
