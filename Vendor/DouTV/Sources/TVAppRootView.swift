// Modified by MyATV on 2026-12-17 for embedded navigation.
import SwiftUI

struct TVAppRootView: View {
    @ObservedObject var model: FeedViewModel
    var initialSection: String? = nil
    @Namespace private var authorPlaybackFocusScope
    @State private var focusResetToken = 0

    var body: some View {
        ZStack {
            TVRootView(
                model: model,
                focusResetToken: focusResetToken,
                initialSection: initialSection
            )
            .disabled(model.authorPlaybackContext != nil)
            .allowsHitTesting(model.authorPlaybackContext == nil)
            .accessibilityHidden(model.authorPlaybackContext != nil)

            if model.authorPlaybackContext != nil {
                TVAuthorPlaybackScreen(
                    model: model,
                    uiState: model.authorPlaybackUIState,
                    focusScope: authorPlaybackFocusScope,
                    onClose: {
                        model.endAuthorPlayback()
                    }
                )
                .transition(.opacity)
                .zIndex(10)
            }
        }
        .onChange(of: model.authorPlaybackContext) { previous, current in
            guard previous != nil, current == nil else { return }
            focusResetToken &+= 1
        }
    }
}
