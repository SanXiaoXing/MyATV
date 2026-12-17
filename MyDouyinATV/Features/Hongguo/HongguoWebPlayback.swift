import UIKit
import SwiftUI

extension SiteWebSession {
    // Only inspect the video on the selected public episode. A browser-local blob URL
    // cannot be passed to AVPlayer. Keep that stream in the original page.
    func pollEpisode(_ episode: HongguoEpisode, resume: Double, preferNative: Bool,
                     completion: @escaping (String, Double, Double, Bool, Bool) -> Void) {
        let selector = NSSelectorFromString("evaluateJavaScript:completionHandler:")
        guard let view = webView, view.responds(to: selector),
              view.responds(to: NSSelectorFromString("URL")),
              let current = view.value(forKey: "URL") as? URL,
              Page.hongguo(episode.url).allows(current),
              current.path == episode.url.path || current.path == episode.url.path + "/" + episode.videoID
        else { return }

        let script = """
        (() => {
          const visible = [...document.querySelectorAll('video')].filter(v => {
            const r = v.getBoundingClientRect();
            return r.width > 0 && r.height > 0 && r.bottom > 0 && r.top < innerHeight;
          });
          const v = visible.sort((a,b) => b.clientWidth*b.clientHeight - a.clientWidth*a.clientHeight)[0];
          if (!v || !Number.isFinite(v.duration) || v.duration <= 0) return null;
          const src = v.currentSrc || v.src;
          if (!src || src.includes('/video/public/') || v.duration <= 10.1) return null;
          if (!v.__atvTracking) {
            v.__atvTracking = true;
            const t = \(resume);
            if (t > 0 && t < v.duration) v.currentTime = Math.min(t, Math.max(0, v.duration - 1));
            v.addEventListener('ended', () => { v.__atvFinished = true; }, {once:true});
            if (v.paused) v.play().catch(() => {});
          }
          if (v.seeking) return null;
          const nativeURL = \(preferNative) && !v.mediaKeys && src.startsWith('https:') ? src : '';
          return [nativeURL, v.currentTime, v.duration, v.paused, v.ended || !!v.__atvFinished];
        })()
        """
        let callback: @convention(block) (AnyObject?, NSError?) -> Void = { [weak self, weak view] value, _ in
            guard let view, self?.webView === view, let fields = value as? [Any], fields.count == 5,
                  let source = fields[0] as? String, let seconds = fields[1] as? Double,
                  let duration = fields[2] as? Double, let paused = fields[3] as? Bool,
                  let ended = fields[4] as? Bool else { return }
            completion(source, seconds, duration, paused, ended)
        }
        _ = view.perform(selector, with: script as NSString, with: callback as AnyObject)
    }

    func controlEpisode(pauseOnly: Bool = false) {
        let selector = NSSelectorFromString("evaluateJavaScript:completionHandler:")
        guard let view = webView, view.responds(to: selector) else { return }
        let script = """
        (() => {
          const v = [...document.querySelectorAll('video')].find(v => v.__atvTracking);
          if (!v) return;
          if (!v.paused || \(pauseOnly)) v.pause(); else v.play().catch(() => {});
        })()
        """
        _ = view.perform(selector, with: script as NSString, with: nil)
    }
}
