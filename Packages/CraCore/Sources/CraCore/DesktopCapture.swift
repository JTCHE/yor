#if canImport(CoreGraphics)
import CoreGraphics
#endif
import Foundation

/// Capture… on Windows and Linux: one page's capture mode (the Mac's CaptureOverlay), decided here with ContentCapture and drawn
/// by the interface over the page. Places are in the picture's pixels, which are the page's own: the interface turns them to its own.
public struct DesktopCapture: Equatable, Sendable {
    public let page: UUID
    /// Its number: the engine keeps what is taken under it.
    public let turn: Int
    /// The picture of the page on show, once there is one, and its size.
    public private(set) var shot: Int?
    public private(set) var size: CGSize = .zero
    /// What a click takes now.
    public private(set) var element: CGRect?
    /// Capture Image…: the image, taken as the picture comes.
    public var lift: CGRect?
    private var asked: Int?
    private var again = false
    private var pointer: Point?
    private var probing = false
    private var pending = false
    private var stack: ContentCapture.PickerStack?
    private var deeper = false

    private struct Point: Equatable { var x, y: CGFloat }

    public init(page: UUID, turn: Int) { (self.page, self.turn) = (page, turn) }

    // MARK: The page's picture (#195: taken again as the page scrolls, one at a time, the latest wish waiting)

    /// Whether to take one now, as number `n`.
    public mutating func takes(_ n: Int) -> Bool {
        guard asked == nil else {
            again = true
            return false
        }
        asked = n
        return true
    }

    public enum Came: Equatable, Sendable {
        /// Not this mode's.
        case ignored
        /// It is on show; `drops`: the one before it; `again`: another is wanted.
        case shown(drops: Int?, again: Bool)
        /// The first one failed: the mode ends.
        case failed
    }

    public mutating func came(_ n: Int, taken: Bool, size: CGSize) -> Came {
        guard asked == n else { return .ignored }
        asked = nil
        let more = again
        again = false
        guard taken, size.width > 0, size.height > 0 else { return shot == nil ? .failed : .shown(drops: nil, again: more) }
        let before = shot
        (shot, self.size) = (n, size)
        return .shown(drops: before, again: more)
    }

    // MARK: The element under the pointer: one question at a time, the latest point waiting

    /// The pointer moved, or left with nil. The place to ask the page about now, if any.
    public mutating func points(at p: CGPoint?, deeper: Bool) -> CGPoint? {
        guard let p else {
            (pointer, stack, element, pending) = (nil, nil, nil, false)
            return nil
        }
        let moved = pointer != Point(x: p.x, y: p.y)
        pointer = Point(x: p.x, y: p.y)
        if self.deeper != deeper {
            self.deeper = deeper
            choose()
        }
        return moved ? asks() : nil
    }

    /// What is under the pointer moved with the page.
    public mutating func asks() -> CGPoint? {
        guard let pointer else { return nil }
        guard !probing else {
            pending = true
            return nil
        }
        probing = true
        return CGPoint(x: pointer.x, y: pointer.y)
    }

    /// ContentCapture.pickerScript's answer, as JSON. The place to ask about next, if the pointer moved on.
    public mutating func answered(_ json: String) -> CGPoint? {
        probing = false
        let next = pending
        pending = false
        guard pointer != nil else { return nil }
        stack = Self.object(json).flatMap(ContentCapture.pickerStack(from:))
        choose()
        return next ? asks() : nil
    }

    private mutating func choose() {
        guard let pointer else { return }
        let rect = stack.flatMap { ContentCapture.elementRect(ContentCapture.choose(in: $0, deeper: deeper), scale: 1, pageBounds: CGRect(origin: .zero, size: size)) }
        // An answer about where the pointer was.
        if let rect, !rect.insetBy(dx: -2, dy: -2).contains(CGPoint(x: pointer.x, y: pointer.y)) { return }
        element = rect
    }

    /// Where Capture Image…'s image is, from ContentCapture.imageRectScript's answer.
    public static func image(_ json: String) -> CGRect? {
        object(json).flatMap { ContentCapture.elementRect(fromPicker: $0, scale: 1, pageBounds: CGRect(x: 0, y: 0, width: 1e6, height: 1e6)) }
    }

    private static func object(_ json: String) -> [String: Any]? { (try? JSONSerialization.jsonObject(with: Data(json.utf8))) as? [String: Any] }

    /// The wheel over the mode scrolls what is under it on the page, as a wheel there would. All in the page's pixels.
    public static func scrollScript(x: CGFloat, y: CGFloat, dx: CGFloat, dy: CGFloat) -> String {
        """
        (() => {
          const vv = visualViewport, dpr = devicePixelRatio, k = vv.scale;
          const px = \(Double(x)) / dpr / k + vv.offsetLeft, py = \(Double(y)) / dpr / k + vv.offsetTop;
          const by = {left: \(Double(dx)) / dpr / k, top: \(Double(dy)) / dpr / k, behavior: 'instant'};
          let el = document.elementFromPoint(px, py);
          for (let i = 0; el && el.shadowRoot && i < 16; i++) {
            const inner = el.shadowRoot.elementFromPoint(px, py);
            if (!inner || inner === el) break;
            el = inner;
          }
          const scrolls = o => o === 'auto' || o === 'scroll';
          for (; el && el !== document.body && el !== document.documentElement; el = el.parentElement || (el.getRootNode() || {}).host) {
            const s = getComputedStyle(el), left = el.scrollLeft, top = el.scrollTop;
            if (!scrolls(s.overflowX) && !scrolls(s.overflowY)) continue;
            el.scrollBy(by);
            if (el.scrollLeft !== left || el.scrollTop !== top) return true;
          }
          scrollBy(by);
          return true;
        })()
        """
    }

    // MARK: What becomes of it

    /// CaptureMenuLayout's rows that there are here: no Messages, and no easels or editor yet.
    public static var rows: [[CaptureMenuLayout.Row]] {
        CaptureMenuLayout.sections(easels: []).map { $0.filter { [.copy, .save, .retake].contains($0.item) } }.filter { !$0.isEmpty }
    }

    /// PageCommands.captureFileName.
    public static func fileName(_ date: Date, in zone: TimeZone = .current) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = zone
        f.dateFormat = "yyyy-MM-dd 'at' HH.mm.ss"
        return "Cra Capture \(f.string(from: date)).png"
    }

    // MARK: What the interface draws, as `desktop/ui/src/capture.json`

    struct Look: Encodable {
        struct Tones: Encodable { var fill, text, icon, divider, field, prompt, hover, hoverText: String }
        struct Menu: Encodable { var width, fieldTop, fieldHeight, fieldInset, fieldGap, row, sectionGap, bottom, gap, liftedGap, margin: Double }
        struct Portrait: Encodable {
            var canvas, page, margin, frame, rim, frameRadius, pageRadius, mark, frameAlpha, rimAlpha, markAlpha, angle: Double
            var stops: [String]
            var size, button, preview, toggle, slider, previewPage: [Double]
            var previewRadius, middle, website, dot, ring, knob, previewFrame: Double
        }
        var dragThreshold, minimum, clearance, ring, radius: Double
        var light, dark: Tones
        var menu: Menu
        var portrait: Portrait
    }

    public static var json: String {
        typealias C = ContentCapture
        typealias M = CaptureMenuLayout
        typealias P = PortraitCapture
        func ink(_ i: CaptureMenuTones.Ink) -> String {
            let byte = { (v: Double) in String(Int((v * 255).rounded())) }
            return "rgb(\([i.rgb.r, i.rgb.g, i.rgb.b].map(byte).joined(separator: " ")) / \(i.alpha))"
        }
        func tones(_ dark: Bool) -> Look.Tones {
            let t = CaptureMenuTones(dark: dark)
            return .init(fill: ink(t.fill), text: ink(t.text), icon: ink(t.icon), divider: ink(t.divider), field: ink(t.field), prompt: ink(t.prompt), hover: ink(t.hover), hoverText: ink(t.hoverText))
        }
        func box(_ r: CGRect) -> [Double] { [r.minX, r.minY, r.width, r.height].map(Double.init) }
        func box(_ s: CGSize) -> [Double] { [s.width, s.height].map(Double.init) }
        typealias O = P.Popover
        return encoded(Look(
            dragThreshold: Double(C.dragThreshold), minimum: Double(C.minimumSize), clearance: Double(C.elementClearance), ring: Double(C.lensRing), radius: Double(C.lensInnerRadius),
            light: tones(false), dark: tones(true),
            menu: .init(width: Double(M.width), fieldTop: Double(M.fieldTop), fieldHeight: Double(M.fieldHeight), fieldInset: Double(M.fieldInset), fieldGap: Double(M.fieldGap), row: Double(M.rowHeight),
                        sectionGap: Double(M.sectionGap), bottom: Double(M.bottom), gap: Double(C.menuGap), liftedGap: Double(C.liftedMenuGap), margin: Double(C.menuMargin)),
            portrait: .init(canvas: Double(P.canvasWidth), page: Double(P.pageWidth), margin: Double(P.margin), frame: Double(P.frameWidth), rim: Double(P.rimWidth), frameRadius: Double(P.frameRadius),
                            pageRadius: Double(P.pageRadius), mark: Double(P.watermarkHeight), frameAlpha: Double(P.frameAlpha), rimAlpha: Double(P.rimAlpha), markAlpha: Double(P.watermarkAlpha), angle: P.gradientAngle,
                            stops: P.sliderStops.map(DesktopPortrait.css), size: box(O.size), button: box(O.button), preview: box(O.preview), toggle: box(O.watermarkSwitch), slider: box(O.slider),
                            previewPage: box(O.previewPage), previewRadius: Double(O.previewRadius), middle: Double(O.choiceMidY), website: Double(O.websiteDotX), dot: Double(O.dot), ring: Double(O.ring),
                            knob: Double(O.knob), previewFrame: Double(O.previewFrame))))
    }

    /// ContentCapture's and PortraitCapture's own answers, which the interface's tests compare its to.
    public static var samples: String {
        struct Samples: Encodable {
            struct Beside: Encodable { var menu, lens, bounds, at: [Double] }
            struct Lifted: Encodable { var image, menu, bounds, at, menuAt: [Double] }
            struct Pixels: Encodable { var rect, page, image, at: [Double] }
            struct Framed: Encodable { var page, canvas, at, mark, preview: [Double]; var aspect: Double }
            var beside: [Beside], lifted: [Lifted], pixels: [Pixels], framed: [Framed]
        }
        func box(_ r: CGRect) -> [Double] { [r.minX, r.minY, r.width, r.height].map(Double.init) }
        func box(_ s: CGSize) -> [Double] { [s.width, s.height].map(Double.init) }
        let page = CGRect(x: 0, y: 0, width: 900, height: 700), menu = CGSize(width: ContentCapture.liftedMenuGap + 263, height: 200)
        let lenses = [CGRect(x: 100, y: 80, width: 300, height: 200), CGRect(x: 600, y: 80, width: 280, height: 90), CGRect(x: 20, y: 600, width: 860, height: 90), CGRect(x: 0, y: 0, width: 900, height: 700)]
        let images = [CGSize(width: 200, height: 120), CGSize(width: 1400, height: 300), CGSize(width: 333, height: 650)]
        let framed = [CGSize(width: 2520, height: 1323), CGSize(width: 1387, height: 917), CGSize(width: 800, height: 1600)]
        return encoded(Samples(
            beside: lenses.map { .init(menu: box(menu), lens: box($0), bounds: box(page), at: box(ContentCapture.menuFrame(size: menu, besideLens: $0, in: page))) },
            lifted: images.map {
                let l = ContentCapture.liftedLayout(image: $0, menu: menu, in: page)
                return .init(image: box($0), menu: box(menu), bounds: box(page), at: box(l.image), menuAt: box(l.menu))
            },
            pixels: [CGRect(x: 10.5, y: 20.25, width: 100, height: 50), CGRect(x: 850, y: 690, width: 100, height: 100)].map {
                .init(rect: box($0), page: box(page.size), image: [1350, 1050], at: box(ContentCapture.pixelRect(for: $0, pageSize: page.size, imageSize: CGSize(width: 1350, height: 1050))))
            },
            framed: framed.map {
                let l = PortraitCapture.layout(page: $0, watermarkAspect: 7.5)
                return .init(page: box($0), canvas: box(l.canvas), at: box(l.page), mark: l.watermark.map(box) ?? [], preview: box(PortraitCapture.Popover.pageRect(for: $0)), aspect: 7.5)
            }))
    }

    private static func encoded(_ value: some Encodable) -> String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes, .prettyPrinted]
        return ((try? encoder.encode(value)).map { String(decoding: $0, as: UTF8.self) } ?? "{}") + "\n"
    }
}

/// Share… where the system has no panel for it (Linux).
public enum PageShare {
    /// A new message with the page's title and link.
    public static func mail(title: String, url: String) -> String? {
        let kept = CharacterSet(charactersIn: "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~")
        guard let subject = title.addingPercentEncoding(withAllowedCharacters: kept), let body = url.addingPercentEncoding(withAllowedCharacters: kept) else { return nil }
        return "mailto:?subject=\(subject)&body=\(body)"
    }
}

/// Capture in Portrait Mode's popover there (PortraitCapturePopover): its choices and the colours they make.
public struct DesktopPortrait: Equatable, Sendable {
    public let page: UUID
    /// The page's picture; nil until it came.
    public var shot: Int?
    public var size: CGSize = .zero
    public let turn: Int
    public var choices: PortraitCapture.Choices
    /// The page's own colour.
    public var site: PortraitCapture.RGB?

    public init(page: UUID, turn: Int, choices: PortraitCapture.Choices, site: String?) {
        (self.page, self.turn, self.choices, self.site) = (page, turn, choices, PortraitCapture.parseColor(site))
        // The computer's wallpaper isn't read here: the Mac's choice of it falls back to the page's colour.
        if self.choices.background == .wallpaper { self.choices.background = .website }
    }

    public struct Look: Encodable, Equatable, Sendable {
        public var website: Bool
        public var position: Double
        public var mark: Bool
        /// The background's ends, the site's dot, and black on a light background.
        public var leading, trailing, site: String
        public var light: Bool
    }

    public var look: Look {
        let picked = PortraitCapture.sliderColor(at: choices.colorPosition), website = choices.background != .color
        let ends = PortraitCapture.gradient(for: website ? site ?? picked : picked), l = ends.leading
        return .init(website: website, position: choices.colorPosition, mark: !choices.hidesWatermark, leading: Self.css(l), trailing: Self.css(ends.trailing), site: Self.css(site ?? picked),
                     light: 0.299 * l.r + 0.587 * l.g + 0.114 * l.b > 0.5)
    }

    /// Whether `title` is one of its controls; `x` the slider's position.
    public mutating func pick(_ title: String, x: Double?) -> Bool {
        switch title {
        case "website": choices.background = .website
        case "color":
            guard let x else { return false }
            choices = .init(background: .color, colorPosition: x, hidesWatermark: choices.hidesWatermark)
        case "watermark": choices.hidesWatermark.toggle()
        default: return false
        }
        return true
    }

    static func css(_ c: PortraitCapture.RGB) -> String { "rgb(\(c.bytes.map(String.init).joined(separator: " ")))" }
}
