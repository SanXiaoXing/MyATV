// MyATV embedding adapter for DouTV, 2026-12-17.
import SwiftUI

public enum DouTVDestination: String {
    case recommended, following, live, search, messages, profile, settings, about
}

public struct DouTVScreen: View {
    @Environment(\.scenePhase) private var phase
    @StateObject private var model = FeedViewModel()
    private let destination: DouTVDestination

    public init(_ destination: DouTVDestination = .recommended) {
        self.destination = destination
    }

    public var body: some View {
        TVAppRootView(model: model, initialSection: destination.rawValue)
            .preferredColorScheme(.dark)
            .onChange(of: phase) { _, newPhase in
                if newPhase == .active { model.resumeIfNeeded() }
                else { model.pauseForInactivity() }
            }
    }
}
