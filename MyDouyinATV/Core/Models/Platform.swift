import Foundation

enum Platform: String, CaseIterable, Identifiable {
    case douyin = "抖音"
    case hongguo = "红果短剧"
    case renren = "人人视频"
    case tvbox = "TVBox"

    var id: String { rawValue }

    var icon: String {
        switch self {
        case .douyin: return "music.note"
        case .hongguo: return "play.rectangle.on.rectangle"
        case .renren: return "film"
        case .tvbox: return "tv"
        }
    }
}
