import Combine
import UIKit
import SwiftUI

@MainActor
final class SiteWebSession: NSObject, ObservableObject {
    @Published private(set) var webView: UIView?
    @Published private(set) var status = "准备打开网页…"
    private var timeout: Task<Void, Never>?

    enum Page {
        case profile, home, hongguo(URL), renren(URL)

        var url: URL? {
            switch self {
            case .profile: return URL(string: "https://www.douyin.com/user/self")
            case .home: return URL(string: "https://www.douyin.com/")
            case .hongguo(let url), .renren(let url): return url
            }
        }

        func allows(_ url: URL) -> Bool {
            switch self {
            case .profile, .home: return DouyinClient.allowed(url)
            case .renren:
                return url.scheme == "https" && url.host == "mh.yichengwlkj.com" &&
                    url.user == nil && url.password == nil && (url.port == nil || url.port == 443)
            case .hongguo:
                guard url.scheme == "https", url.user == nil, url.password == nil,
                      url.port == nil || url.port == 443, let host = url.host?.lowercased() else { return false }
                return host == "hongguoduanju.com" || host.hasSuffix(".hongguoduanju.com")
            }
        }
    }

    private var initialPage: Page?

    func readRenren(_ script: String, completion: @escaping (String) -> Void) {
        let selector = NSSelectorFromString("evaluateJavaScript:completionHandler:")
        guard case .renren? = initialPage, let view = webView, view.responds(to: selector),
              view.responds(to: NSSelectorFromString("URL")),
              let url = view.value(forKey: "URL") as? URL, initialPage?.allows(url) == true else { return }
        let callback: @convention(block) (AnyObject?, NSError?) -> Void = { [weak self, weak view] result, _ in
            guard let view, self?.webView === view, let text = result as? String else { return }
            completion(text)
        }
        _ = view.perform(selector, with: script as NSString, with: callback as AnyObject)
    }

    func open(_ page: Page) {
        guard let url = page.url, (initialPage ?? page).allows(url) else { return }
        initialPage = page
        if webView == nil {
            guard let view = SiteWebRuntime.makeView() else {
                status = "当前系统无法创建独立的网页窗口。"
                return
            }
            view.setValue(self, forKey: "navigationDelegate")
            webView = view
        }
        status = "正在加载 \(url.host ?? "")…"
        timeout?.cancel()
        timeout = Task { [weak self] in
            do { try await Task.sleep(nanoseconds: 25_000_000_000) } catch { return }
            self?.status = "加载超时，请重试或退出。"
        }
        let request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 20)
        _ = webView?.perform(NSSelectorFromString("loadRequest:"), with: request as NSURLRequest)
    }

    func close() {
        timeout?.cancel()
        webView?.setValue(nil, forKey: "navigationDelegate")
        _ = webView?.perform(NSSelectorFromString("stopLoading"))
        webView?.removeFromSuperview()
        webView = nil
    }

    // Keep login inside the visible website. No login cookies or page contents are exported.
    @objc(webView:decidePolicyForNavigationAction:decisionHandler:)
    func decide(_ view: UIView, action: NSObject, completion: @escaping (Int) -> Void) {
        guard action.responds(to: NSSelectorFromString("request")),
              let request = action.value(forKey: "request") as? NSURLRequest,
              let url = request.url, initialPage?.allows(url) == true else {
            completion(0)
            return
        }
        completion(1)
    }

    @objc(webView:didFinishNavigation:)
    func finished(_ view: UIView, navigation: NSObject?) {
        guard webView === view else { return }
        timeout?.cancel()
        let host = view.responds(to: NSSelectorFromString("URL")) ? (view.value(forKey: "URL") as? URL)?.host : nil
        status = (host ?? "网页") + " · 网页已加载"
    }

    @objc(webView:didFailNavigation:withError:)
    func failed(_ view: UIView, navigation: NSObject?, error: NSError) {
        guard webView === view, error.code != NSURLErrorCancelled else { return }
        timeout?.cancel()
        status = "网页加载失败（\(error.code)），请重试。"
    }

    @objc(webView:didFailProvisionalNavigation:withError:)
    func failedToStart(_ view: UIView, navigation: NSObject?, error: NSError) {
        failed(view, navigation: navigation, error: error)
    }

    @objc(webViewWebContentProcessDidTerminate:)
    func terminated(_ view: UIView) {
        guard webView === view else { return }
        close()
        status = "网页进程已停止，请重新打开页面。"
    }

    func click(at point: CGPoint) {
        let selector = NSSelectorFromString("evaluateJavaScript:completionHandler:")
        guard let view = webView, view.responds(to: selector) else {
            status = "当前系统不支持网页指针操作。"
            return
        }
        // Only forward an explicit remote click. Never read form fields or DOM values.
        let script = "document.elementFromPoint(innerWidth * \(Double(point.x)), innerHeight * \(Double(point.y)))?.click()"
        _ = view.perform(selector, with: script as NSString, with: nil)
    }
}
