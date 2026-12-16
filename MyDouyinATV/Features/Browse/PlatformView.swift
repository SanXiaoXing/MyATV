import SwiftUI

struct PlatformView: View {
    let platform: Platform

    var body: some View {
        switch platform {
        case .douyin: DouyinView()
        case .hongguo: HongguoView()
        case .renren: RenrenView()
        case .tvbox: TVBoxView()
        }
    }
}
