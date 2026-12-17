import SwiftUI

struct PlatformView: View {
    let platform: Platform

    var body: some View {
        switch platform {
        case .douyin: DouTVShelf()
        case .hongguo: HongguoView()
        case .renren: RenrenView()
        case .tvbox: TVBoxView()
        }
    }
}
