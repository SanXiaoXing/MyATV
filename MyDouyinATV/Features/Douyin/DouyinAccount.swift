import Combine
import UIKit
import SwiftUI
import Security
import CoreImage.CIFilterBuiltins

private enum DouyinVault {
    static var key: [String: Any] {
        [kSecClass as String: kSecClassGenericPassword,
         kSecAttrService as String: "MyDouyinATV.Douyin",
         kSecAttrAccount as String: "current"]
    }

    static func restore(into client: DouyinClient) -> Bool {
        var query = key
        query[kSecReturnData as String] = true
        var value: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &value) == errSecSuccess,
              let data = value as? Data,
              let rows = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [[String: Any]],
              let store = client.session.configuration.httpCookieStorage else { return false }
        for row in rows {
            let fields = Dictionary(uniqueKeysWithValues: row.map { (HTTPCookiePropertyKey(rawValue: $0.key), $0.value) })
            if let cookie = HTTPCookie(properties: fields) { store.setCookie(cookie) }
        }
        return !(store.cookies ?? []).isEmpty
    }

    static func save(_ client: DouyinClient) throws {
        guard let url = URL(string: "https://www.douyin.com/"),
              let cookies = client.session.configuration.httpCookieStorage?.cookies(for: url),
              !cookies.isEmpty else { throw DouyinError.storage }
        let rows = cookies.compactMap { cookie in
            cookie.properties.map { properties in
                Dictionary(uniqueKeysWithValues: properties.compactMap { key, value -> (String, Any)? in
                    guard PropertyListSerialization.propertyList([value], isValidFor: .binary) else { return nil }
                    return (key.rawValue, value)
                })
            }
        }
        let data = try PropertyListSerialization.data(fromPropertyList: rows, format: .binary, options: 0)
        let attrs: [String: Any] = [kSecValueData as String: data,
                                   kSecAttrAccessible as String: kSecAttrAccessibleWhenUnlockedThisDeviceOnly]
        let result = SecItemUpdate(key as CFDictionary, attrs as CFDictionary)
        if result == errSecItemNotFound {
            guard SecItemAdd(key.merging(attrs) { _, new in new } as CFDictionary, nil) == errSecSuccess
            else { throw DouyinError.storage }
        } else if result != errSecSuccess { throw DouyinError.storage }
    }

    static func clear() throws {
        let status = SecItemDelete(key as CFDictionary)
        if status != errSecSuccess && status != errSecItemNotFound { throw DouyinError.storage }
    }
}

@MainActor
final class DouyinAccount: ObservableObject {
    @Published private(set) var client = DouyinClient()
    @Published private(set) var user: DouyinAuthor?
    @Published var notice: String?

    func restore() async {
        let original = client
        let candidate = DouyinClient()
        guard DouyinVault.restore(into: candidate) else { return }
        do {
            let profile = try await candidate.profile()
            guard client === original, !Task.isCancelled else { return }
            user = profile
            client = candidate
        } catch {
            guard client === original, !Task.isCancelled else { return }
            notice = "暂时无法恢复抖音登录，请重试或重新扫码。"
        }
    }

    func accept(_ candidate: DouyinClient, profile: DouyinAuthor) throws {
        try Task.checkCancellation()
        try DouyinVault.save(candidate)
        notice = nil
        user = profile
        client = candidate
    }

    func logout() {
        do {
            try DouyinVault.clear()
            client.session.invalidateAndCancel()
            user = nil
            client = DouyinClient()
            notice = nil
        } catch { notice = error.localizedDescription }
    }
}

struct DouyinAccountView: View {
    @EnvironmentObject private var account: DouyinAccount
    @State private var login = false
    @State private var confirm = false
    @State private var webLogin = false

    var body: some View {
        VStack(spacing: 32) {
            Image(systemName: "person.crop.circle").font(.system(size: 96))
            Text(account.user?.name ?? "抖音账号").font(.title)
            if let message = account.notice { Text(message).foregroundStyle(.secondary) }
            if let user = account.user {
                HStack {
                    NavigationLink("关注") { DouyinPrivateView(following: true) }
                    NavigationLink("收藏") { DouyinPrivateView(following: false) }
                    Button("退出登录") { confirm = true }
                }
                Text("已登录 · " + user.name).font(.caption)
            } else if account.notice != nil {
                Button("重试恢复") { Task { await account.restore() } }
                Button("清除登录状态") { account.logout() }
            }
            Button(account.user == nil ? "扫码登录" : "重新扫码") { login = true }
            Button("网页登录（实验）") { webLogin = true }
            Text("仅在网页内生效，关闭后结束会话。").font(.caption).foregroundStyle(.secondary)
        }
        .sheet(isPresented: $login) { DouyinLoginView() }
        .fullScreenCover(isPresented: $webLogin) { SiteBrowser(page: .profile) }
        .alert("退出当前抖音账号？", isPresented: $confirm) {
            Button("取消", role: .cancel) {}
            Button("退出", role: .destructive) { account.logout() }
        }
    }
}

struct DouyinLoginView: View {
    @EnvironmentObject private var account: DouyinAccount
    @Environment(\.dismiss) private var dismiss
    @State private var qr: UIImage?
    @State private var status = "正在获取二维码…"
    @State private var revision = 0
    @State private var webLogin = false

    var body: some View {
        VStack(spacing: 30) {
            Text("使用抖音扫码登录").font(.title)
            if let qr {
                Image(uiImage: qr).interpolation(.none).resizable()
                    .scaledToFit().frame(width: 390, height: 390).padding(24).background(.white)
            }
            Text(status).font(.callout)
            HStack {
                Button("刷新二维码") { revision += 1 }
                if qr == nil {
                    Button("临时网页登录（实验）") { webLogin = true }
                }
                Button("取消") { dismiss() }
            }
        }
        .fullScreenCover(isPresented: $webLogin) { SiteBrowser(page: .profile) }
        .task(id: webLogin ? nil : revision) {
            guard !webLogin else { return }
            qr = nil
            status = "正在获取二维码…"
            do { try await login() }
            catch where !Task.isCancelled {
                qr = nil
                status = error.localizedDescription
            } catch {}
        }
    }

    private func image(_ value: DouyinJSON) -> UIImage? {
        if let raw = value["qrcode"] as? String,
           let data = Data(base64Encoded: String(raw.split(separator: ",").last ?? "")),
           let image = UIImage(data: data) { return image }
        guard let text = value["qrcode_index_url"] as? String, !text.isEmpty else { return nil }
        let filter = CIFilter.qrCodeGenerator()
        filter.message = Data(text.utf8)
        guard let output = filter.outputImage,
              let cg = CIContext().createCGImage(output, from: output.extent) else { return nil }
        return UIImage(cgImage: cg)
    }

    @MainActor private func login() async throws {
        let candidate = DouyinClient()
        let original = account.client
        var params = ["service": "https://www.douyin.com", "need_logo": "false",
                      "need_short_url": "true", "account_sdk_source": "sso",
                      "sdk_version": "2.2.7-beta.6", "language": "zh"]
        func call(_ path: String) async throws -> DouyinJSON {
            let request = try DouyinClient.request(path, params, sso: true)
            let json = try DouyinPage.object(await candidate.fetch(request))
            try Task.checkCancellation()
            guard let data = json["data"] as? DouyinJSON else { throw DouyinError.unavailable }
            return data
        }
        let code = try await call("/get_qrcode/")
        guard let token = code["token"] as? String, !token.isEmpty,
              let bitmap = image(code) else { throw DouyinError.unavailable }
        qr = bitmap
        status = "请在手机上确认授权"
        params["token"] = token
        for _ in 0..<60 {
            try await Task.sleep(nanoseconds: 2_000_000_000)
            let result = try await call("/check_qrconnect/")
            switch String(describing: result["status"] ?? "") {
            case "2": status = "已扫码，请在手机上确认"
            case "3":
                if let redirect = result["redirect_url"] as? String, !redirect.isEmpty {
                    guard let url = URL(string: redirect), DouyinClient.allowed(url) else {
                        throw DouyinError.unavailable
                    }
                    _ = try await candidate.fetch(URLRequest(url: url))
                }
                let user = try await candidate.profile()
                guard account.client === original else { throw DouyinError.cancelled }
                try account.accept(candidate, profile: user)
                dismiss()
                return
            case "4": throw DouyinError.cancelled
            case "5": throw DouyinError.expired
            case "1", "0": continue
            default: throw DouyinError.unavailable
            }
        }
        throw DouyinError.expired
    }
}
