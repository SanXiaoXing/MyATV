import Combine
import SwiftUI

@MainActor
final class HongguoStore: ObservableObject {
    struct Section {
        var items: [HongguoSeries] = []
        var next: Int? = 1
        var loading = false
        var error: String?
    }

    @Published private var sections: [HongguoRank: Section] = [:]
    private var pending: [HongguoRank: Task<Void, Never>] = [:]

    subscript(rank: HongguoRank) -> Section { sections[rank] ?? Section() }

    func start(_ rank: HongguoRank) {
        if sections[rank] == nil { load(rank) }
    }

    func load(_ rank: HongguoRank, refresh: Bool = false) {
        var state = self[rank]
        guard !state.loading, let number = refresh ? 1 : state.next else { return }
        state.loading = true
        state.error = nil
        sections[rank] = state
        pending[rank] = Task {
            defer { pending[rank] = nil }
            do {
                let page = try await HongguoClient.fetch(rank, page: number)
                if refresh { state.items.removeAll() }
                var ids = Set(state.items.map(\.id))
                for show in page.rankList where !show.id.isEmpty && ids.insert(show.id).inserted {
                    state.items.append(show)
                }
                state.next = number < page.pagination.totalPages && !page.rankList.isEmpty ? number + 1 : nil
            } catch {
                state.error = error.localizedDescription
            }
            state.loading = false
            sections[rank] = state
        }
    }

    func search(_ keyword: String) -> [HongguoSeries] {
        var ids = Set<String>()
        return HongguoRank.allCases.flatMap { self[$0].items }.filter {
            $0.matches(keyword) && ids.insert($0.id).inserted
        }
    }

    func expandSearch() async {
        // Limit simultaneous requests to one page per ranking and stop failed rankings.
        for _ in 0..<5 {
            guard !Task.isCancelled else { return }
            let ranks = HongguoRank.allCases.filter { self[$0].next != nil && self[$0].error == nil }
            if ranks.isEmpty { return }
            for rank in ranks { load(rank) }
            for rank in ranks { await pending[rank]?.value }
        }
    }
}
