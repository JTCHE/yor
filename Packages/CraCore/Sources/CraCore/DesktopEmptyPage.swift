import Foundation

/// A page whose load ended with nothing drawn yet, as an app that builds itself with scripts is: on Windows and Linux the loading
/// bar stays until it draws. A person took the white page for a finished one.
public enum DesktopEmptyPage {
    /// How long the bar waits for a page that never draws, and how often the page is asked.
    public static let patience: TimeInterval = 10, every: TimeInterval = 0.25

    /// Whether a load that ended leaves something to wait for: only a website's.
    public static func waits(url: String) -> Bool {
        let scheme = URL(string: url)?.scheme?.lowercased()
        return scheme == "http" || scheme == "https"
    }

    /// "true" once the page shows something. A page of frames draws in them, a file of another kind has a viewer of its own, and one out
    /// of sight draws nothing until it is seen. Still on about:blank, nothing came: the load was stopped, or had no page to give.
    public static let drawn = """
        document.contentType!=='text/html'||document.visibilityState!=='visible'||performance.getEntriesByName('first-contentful-paint').length>0\
        ||[...document.querySelectorAll('iframe,frame,embed,object,video')].some(e=>{const r=e.getBoundingClientRect();return r.width>200&&r.height>150})||location.href==='about:blank'
        """

    /// After an answer (nil: none came), `waited` seconds after the load ended.
    public static func stillEmpty(answer: String?, waited: TimeInterval) -> Bool { answer == "false" && waited < patience }
}
