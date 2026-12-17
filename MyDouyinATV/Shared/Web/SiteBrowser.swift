import UIKit
import SwiftUI

struct SiteBrowser: View {
    let page: SiteWebSession.Page
    @Environment(\.dismiss) private var dismiss
    @StateObject private var session: SiteWebSession
    private let onReload: (() -> Void)?

    init(page: SiteWebSession.Page, session: SiteWebSession? = nil, onReload: (() -> Void)? = nil) {
        self.page = page
        _session = StateObject(wrappedValue: session ?? SiteWebSession())
        self.onReload = onReload
    }
    @State private var pointer = false
    @State private var position = CGPoint(x: 0.5, y: 0.5)

    var body: some View {
        VStack(spacing: 18) {
            if pointer && session.webView != nil {
                Text("方向键移动指针，确认点击，返回键退出指针模式").font(.callout)
            } else {
                HStack(spacing: 28) {
                    if case .renren = page {
                        Button("重新加载") { session.open(page) }
                    } else if case .hongguo = page {
                        Button("重新加载本集") {
                            if let onReload { onReload() } else { session.open(page) }
                        }
                    } else {
                        Button("登录页") { session.open(.profile) }
                        if session.webView != nil {
                            Button("网页首页") { session.open(.home) }
                        }
                    }
                    if session.webView != nil {
                        Button("使用指针") { pointer = true }
                    }
                    Button("关闭网页") { dismiss() }
                }
                .focusSection()
            }
            Text(session.status).font(.caption).foregroundStyle(.secondary)
            if let view = session.webView {
                WebSurface(view: view)
                    .id(ObjectIdentifier(view))
                    .overlay {
                        if pointer {
                            GeometryReader { bounds in
                                Circle().fill(.white.opacity(0.75))
                                    .frame(width: 26, height: 26)
                                    .overlay(Circle().stroke(.black, lineWidth: 3))
                                    .position(x: position.x * bounds.size.width,
                                              y: position.y * bounds.size.height)
                            }
                            .contentShape(Rectangle())
                            .focusable()
                            .onTapGesture { session.click(at: position) }
                            .onMoveCommand { direction in
                                switch direction {
                                case .left: position.x -= 0.0125
                                case .right: position.x += 0.0125
                                case .up: position.y -= 0.02
                                case .down: position.y += 0.02
                                default: break
                                }
                                position.x = min(0.995, max(0.005, position.x))
                                position.y = min(0.995, max(0.005, position.y))
                            }
                        }
                    }
            } else {
                Spacer()
                Text("网页实验仅在支持 WebKit 的设备上可用。")
                Spacer()
            }
            if case .profile = page {
                Text("临时网页会话 · 关闭后清除 · 不同步到原生账号")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 22)
        .background(Color.black.ignoresSafeArea())
        .onAppear { session.open(page) }
        .onDisappear { session.close() }
        .onChange(of: session.webView == nil) { _, missing in
            if missing { pointer = false }
        }
        .onExitCommand {
            if pointer { pointer = false } else { dismiss() }
        }
    }
}

struct WebSurface: UIViewRepresentable {
    let view: UIView

    func makeUIView(context: Context) -> UIView {
        let container = UIView()
        view.frame = container.bounds
        view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        container.addSubview(view)
        return container
    }

    func updateUIView(_ container: UIView, context: Context) {}
}
