import SwiftUI

private enum Destination: Hashable {
    case home, platform(Platform), library, settings

    static let menu: [Destination] = [.home] + Platform.allCases.map(Destination.platform) + [.library, .settings]

    var title: String {
        switch self {
        case .home: return "首页"
        case .platform(let platform): return platform.rawValue
        case .library: return "我的"
        case .settings: return "设置"
        }
    }

    var icon: String {
        switch self {
        case .home: return "house"
        case .platform(let platform): return platform.icon
        case .library: return "person"
        case .settings: return "gearshape"
        }
    }

    @MainActor @ViewBuilder var content: some View {
        switch self {
        case .home: HomeView()
        case .platform(let platform): PlatformView(platform: platform)
        case .library: LibraryView()
        case .settings: SettingsView()
        }
    }
}

struct RootView: View {
    @State private var selection = Destination.home

    var body: some View {
        if #available(tvOS 18.0, *) {
            TabView(selection: $selection) {
                ForEach(Destination.menu, id: \.self) { destination in
                    Tab(destination.title, systemImage: destination.icon, value: destination) {
                        NavigationStack { destination.content }
                    }
                }
            }
            .tabViewStyle(.sidebarAdaptable)
        } else {
            NavigationSplitView {
                List(Destination.menu, id: \.self) { destination in
                    Button {
                        selection = destination
                    } label: {
                        HStack {
                            Label(destination.title, systemImage: destination.icon)
                            Spacer()
                            if selection == destination { Image(systemName: "checkmark") }
                        }
                    }
                }
            } detail: {
                NavigationStack { selection.content }
                    .id(selection)
            }
        }
    }
}
