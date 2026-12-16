import Darwin
import ObjectiveC
import UIKit

// tvOS has no public WebKit SDK. Resolve only after the user opens the experiment.
// Keep the runtime loaded for the process lifetime, including after the view closes.
@MainActor
enum SiteWebRuntime {
    private typealias Factory = @convention(c) (AnyClass, Selector) -> Unmanaged<AnyObject>?
    private typealias Initializer = @convention(c) (UnsafeMutableRawPointer, Selector, CGRect, AnyObject) -> Unmanaged<AnyObject>?

    private static let available: Bool = {
        if NSClassFromString("WKWebView") != nil { return true }
        for folder in ["Frameworks", "PrivateFrameworks", "StagedFrameworks/Safari"] {
            let path = "/System/Library/\(folder)/WebKit.framework/WebKit"
            if dlopen(path, RTLD_NOW | RTLD_LOCAL) != nil, NSClassFromString("WKWebView") != nil {
                return true
            }
        }
        return false
    }()

    private static func factory(_ type: AnyClass, _ name: String) -> Unmanaged<AnyObject>? {
        let selector = NSSelectorFromString(name)
        guard let method = class_getClassMethod(type, selector),
              method_getNumberOfArguments(method) == 2 else { return nil }
        let invoke = unsafeBitCast(method_getImplementation(method), to: Factory.self)
        return invoke(type, selector)
    }

    static func makeView() -> UIView? {
        let initialize = NSSelectorFromString("initWithFrame:configuration:")
        guard available, let type = NSClassFromString("WKWebView") as? UIView.Type,
              let configType = NSClassFromString("WKWebViewConfiguration"),
              let storeType = NSClassFromString("WKWebsiteDataStore"),
              let config = factory(configType, "new")?.takeRetainedValue() as? NSObject,
              let store = factory(storeType, "nonPersistentDataStore")?.takeUnretainedValue(),
              config.responds(to: NSSelectorFromString("setWebsiteDataStore:")),
              let method = class_getInstanceMethod(type, initialize),
              method_getNumberOfArguments(method) == 4 else { return nil }

        config.setValue(store, forKey: "websiteDataStore")
        guard let allocated = factory(type, "alloc") else { return nil }
        // The initializer consumes the +1 from alloc, and returns a retained instance.
        let build = unsafeBitCast(method_getImplementation(method), to: Initializer.self)
        guard let view = build(allocated.toOpaque(), initialize, .zero, config)?.takeRetainedValue() as? UIView,
              view.responds(to: NSSelectorFromString("setNavigationDelegate:")),
              view.responds(to: NSSelectorFromString("loadRequest:")),
              view.responds(to: NSSelectorFromString("stopLoading")) else { return nil }
        return view
    }
}
