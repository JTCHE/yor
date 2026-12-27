import Foundation

/// Reader on Windows and Linux (ReaderOverlayView): which pages have an article, and which show it. The article is laid over
/// its page in the page itself, by a script of Cra's own world in a shadow tree that neither the site's styles nor its scripts
/// reach: a link in it is followed by the page, which ends Reader, and the page's find, zoom and menus work on it.
public struct DesktopReader: Equatable, Sendable {
    /// How long after the load a page without an article yet is looked at again (BrowserManager.readerSecondLook).
    public static let secondLook: TimeInterval = 1.5
    /// The room above the title, for the Aa and ✕ buttons.
    static let top = 56

    private var scores: [UUID: Double] = [:]
    private var open: Set<UUID> = []
    private var loads: Set<UUID> = []
    /// Loaded out of sight: looked at once their tab shows.
    private var waiting: Set<UUID> = []

    public init() {}

    public func isOpen(_ page: UUID) -> Bool { open.contains(page) }
    public func offers(_ page: UUID) -> Bool { ReaderArticle.offersReader(score: scores[page]) }
    public func button(_ page: UUID) -> ToolbarComposition.ReaderButton { isOpen(page) ? .open : offers(page) ? .offered : .none }

    /// Websites and files: no page of Cra's, Chromium's or an extension's.
    public static func reads(_ url: String) -> Bool { ["http", "https", "file"].contains(URL(string: url)?.scheme?.lowercased() ?? "") }

    /// The page loads, or has loaded. Whether it is looked at: one out of sight waits until it shows.
    public mutating func loading(_ page: UUID, _ on: Bool, shown: Bool = true) -> Bool {
        if on { loads.insert(page) }
        return !on && loads.remove(page) != nil && looks(page, shown: shown)
    }

    /// Whether to look at it now, else once it shows.
    public mutating func looks(_ page: UUID, shown: Bool) -> Bool {
        if shown { waiting.remove(page) } else { waiting.insert(page) }
        return shown
    }

    /// Those of `shown` that loaded out of sight, to look at now, even while a frame of theirs loads again.
    public func due(_ shown: Set<UUID>) -> Set<UUID> { waiting.intersection(shown) }

    public mutating func found(_ page: UUID, score: Double?) {
        if let score, score.isFinite, score > scores[page] ?? -1 { scores[page] = score }
    }

    public mutating func opened(_ page: UUID) { open.insert(page) }
    public mutating func closed(_ page: UUID) { open.remove(page) }
    /// Its document is another, or it is gone.
    public mutating func left(_ page: UUID) {
        scores[page] = nil
        open.remove(page)
        waiting.remove(page)
    }

    // MARK: The page's side

    private static func literal(_ text: String) -> String {
        (try? JSONSerialization.data(withJSONObject: [text])).map { String(String(decoding: $0, as: UTF8.self).dropFirst().dropLast()) } ?? "\"\""
    }

    private static func inShadow(_ css: String) -> String { css.replacingOccurrences(of: ":root", with: ":host") }

    static func sheet() -> String {
        ".page { all: initial; color-scheme: inherit; display: block; box-sizing: border-box; min-height: 100%; }\n"
            + inShadow(ReaderArticle.rules(top: top)).replacingOccurrences(of: "body {", with: ".page {") + """

        :host { display: block !important; position: fixed !important; inset: 0 !important; width: 100% !important; height: 100% !important; max-width: none !important; max-height: none !important; margin: 0 !important; padding: 0 !important; border: 0 !important;
                overflow: auto !important; overscroll-behavior: contain; outline: 0; background: var(--ground) !important; visibility: visible !important; opacity: 1 !important; }
        """
    }

    /// Lays the article over the page, which gets the keys: "open" when there was some text to read, else "".
    public static func openScript(_ settings: ReaderSettings) -> String {
        """
        (() => {
          window.__craReader?.close();
          const read = \(ReaderArticle.script);
          if (!read.text.trim()) return "";
          const host = document.createElement("div"), root = host.attachShadow({ mode: "closed" });
          const rules = new CSSStyleSheet(), look = new CSSStyleSheet();
          rules.replaceSync(\(literal(sheet())));
          look.replaceSync(\(literal(inShadow(settings.css))));
          root.adoptedStyleSheets = [rules, look];
          const add = (to, tag, name, text) => { const e = document.createElement(tag); if (name) e.className = name; e.textContent = text; to.append(e); return e; };
          const page = add(root, "div", "page", ""), main = add(page, "main", "", ""), meta = [read.byline, read.site].filter(Boolean).join(" · ");
          add(main, "h1", "title", read.title);
          if (meta) add(main, "p", "meta", meta);
          const body = add(main, "div", "", "");
          body.setHTML(read.html, { sanitizer: { elements: ["p", "h1", "h2", "h3", "h4", "h5", "h6", "ul", "ol", "li", "blockquote", "pre", "code", "em", "strong", "b", "i", "u", "a", "img", "figure", "figcaption", "br", "hr", "table", "thead", "tbody", "tr", "td", "th", "sup", "sub"], attributes: ["href", "src", "alt"] } });
          host.popover = "manual"; host.tabIndex = -1; host.setAttribute("role", "article"); host.setAttribute("aria-label", \(literal(L10n.tr("Reader"))));
          const had = document.activeElement;
          // The page's own scroll bar would stand beside the article's.
          const still = new CSSStyleSheet();
          still.replaceSync(":root { overflow: hidden !important; }");
          document.adoptedStyleSheets = [...document.adoptedStyleSheets, still];
          const show = () => { document.documentElement.append(host); host.showPopover(); };
          // A page that draws itself again takes away what isn't its own.
          const kept = new MutationObserver(() => { if (!host.isConnected) { const at = host.scrollTop; show(); host.scrollTop = at; } });
          show(); kept.observe(document.documentElement, { childList: true });
          host.focus({ preventScroll: true });
          window.__craReader = { look, root, host, close() { kept.disconnect(); host.remove(); document.adoptedStyleSheets = document.adoptedStyleSheets.filter((s) => s !== still); delete window.__craReader; had?.focus?.({ preventScroll: true }); } };
          return "open";
        })()
        """
    }

    public static let closeScript = "window.__craReader?.close()"
    /// The line read stays where it is, as ReaderArticle.restyleScript has it: here in the shadow, which scrolls on its own.
    public static func restyleScript(_ settings: ReaderSettings) -> String {
        """
        (() => {
          const reader = window.__craReader;
          if (!reader) return;
          const { host, root, look } = reader, range = document.createRange();
          const at = host.scrollTop > 0 ? document.caretPositionFromPoint(innerWidth / 2, 32, { shadowRoots: [root] }) : null;
          if (at?.offsetNode) range.setStart(at.offsetNode, at.offset);
          const top = range.getBoundingClientRect().top;
          look.replaceSync(\(literal(inShadow(settings.css))));
          if (at?.offsetNode) host.scrollTop += range.getBoundingClientRect().top - top;
        })()
        """
    }

    // MARK: The Aa menu

    /// What the interface draws over the page: its two buttons, and the menu while it is open.
    public struct Look: Codable, Equatable, Sendable {
        public struct Choice: Codable, Equatable, Sendable {
            public var id: String
            public var title: String
            public var on: Bool
            /// A dot in the theme's ground; two halves for Automatic.
            public var dot: [String]?
        }
        public struct Menu: Codable, Equatable, Sendable {
            public var fonts, widths, themes: [Choice]
            public var size: String
            public var shrinks, grows: Bool
        }
        /// CSS colours of the buttons, and of the pointer's round fill.
        public var ink: String
        /// Its ground is dark.
        public var dark: Bool
        public var menu: Menu?
    }

    public static func look(_ settings: ReaderSettings, dark: Bool, menu: Bool) -> Look {
        let shown = settings.theme == .automatic ? dark : settings.theme == .dark
        let light = ReaderSettings.lightColors.ground, night = ReaderSettings.darkColors.ground
        return Look(ink: settings.colors(dark: dark).dim, dark: shown, menu: !menu ? nil : .init(
            fonts: ReaderSettings.Font.allCases.map { .init(id: $0.rawValue, title: $0.title, on: $0 == settings.font) },
            widths: ReaderSettings.Width.allCases.map { .init(id: $0.rawValue, title: $0.title, on: $0 == settings.width) },
            themes: ReaderSettings.Theme.allCases.map {
                let dot = switch $0 { case .automatic: [light, night]; case .light: [light]; case .sepia: [ReaderSettings.sepiaColors.ground]; case .dark: [night] }
                return .init(id: $0.rawValue, title: $0.title, on: $0 == settings.theme, dot: dot)
            },
            size: L10n.tr("\(Int(settings.shownSize)) pt"), shrinks: settings.canShrink, grows: settings.canGrow))
    }

    /// `settings` with the Aa menu's `pick` ("font:sans", "width:wide", "theme:sepia", "size:smaller", "size:larger"); nil for another.
    public static func picking(_ pick: String, in settings: ReaderSettings) -> ReaderSettings? {
        let parts = pick.split(separator: ":").map(String.init)
        guard parts.count == 2 else { return nil }
        var new = settings
        switch parts[0] {
        case "font": guard let font = ReaderSettings.Font(rawValue: parts[1]) else { return nil }; new.font = font
        case "width": guard let width = ReaderSettings.Width(rawValue: parts[1]) else { return nil }; new.width = width
        case "theme": guard let theme = ReaderSettings.Theme(rawValue: parts[1]) else { return nil }; new.theme = theme
        case "size" where parts[1] == "smaller": new = settings.smaller()
        case "size" where parts[1] == "larger": new = settings.larger()
        default: return nil
        }
        return new
    }
}
