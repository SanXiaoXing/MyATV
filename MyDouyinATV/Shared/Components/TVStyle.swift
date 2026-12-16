import SwiftUI

extension Platform {
    var tint: Color {
        switch self {
        case .douyin: return Color(red: 0.28, green: 0.94, blue: 0.93)
        case .hongguo: return Color(red: 1, green: 0.48, blue: 0.37)
        case .renren: return Color(red: 0.55, green: 0.72, blue: 1)
        case .tvbox: return .mint
        }
    }
}

struct PageTitle: View {
    let title: String
    let subtitle: String

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title).font(.system(size: 62, weight: .bold))
            Text(subtitle).font(.callout).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
