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

    // MARK: What becomes of it

    private static let notHere: [CaptureMenuLayout.Item] = [.message]
    /// CaptureMenuLayout's rows that there are here: no Messages. Every easel: the interface shows those that fit, as `shown` does. `inLibrary`: Save to Library has kept it.
    public static func rows(easels: [CaptureMenuLayout.Destination] = [], inLibrary: Bool = false) -> [[CaptureMenuLayout.Row]] {
        var sections = CaptureMenuLayout.sections(easels: [], inLibrary: inLibrary)
        sections[0].removeAll { notHere.contains($0.item) }
        sections[sections.count - 1] += easels.map { .init(.easel($0.id), $0.title.isEmpty ? L10n.tr("Untitled Easel") : $0.title) }
        return sections
    }

    /// CaptureMenuLayout.sections without those, whose place an easel may take.
    static func shown(easels: [CaptureMenuLayout.Destination], filter: String, maxHeight: CGFloat) -> [[CaptureMenuLayout.Row]] {
        let left = CaptureMenuLayout.sections(easels: [], filter: filter).first?.count { notHere.contains($0.item) } ?? 0
        return CaptureMenuLayout.sections(easels: easels, filter: filter, maxHeight: maxHeight + CGFloat(left) * CaptureMenuLayout.rowHeight)
            .map { $0.filter { !notHere.contains($0.item) } }.filter { !$0.isEmpty }
    }

    // MARK: Onto an easel (MainWindowController.captureSource)

    /// What the page says of its scroll and its size, as JSON.
    public static let sourceScript = "JSON.stringify([scrollX, scrollY, innerWidth, innerHeight])"

    /// Where `rect` of the picture came from, for an easel's card: with the page's `answer` it can go live. Nil: not a page of the web.
    public static func source(url: String, title: String, answer: String, rect: CGRect, of size: CGSize) -> Easel.Capture? {
        guard Easel.webAddress(url) != nil else { return nil }
        var capture = Easel.Capture(url: url, title: title.isEmpty ? nil : title, image: "", captured: Date())
        let v = ((try? JSONSerialization.jsonObject(with: Data(answer.utf8))) as? [Any])?.compactMap { ($0 as? NSNumber)?.doubleValue } ?? []
        guard v.count == 4, v.allSatisfy(\.isFinite), v[2] > 0, v[3] > 0, size.width > 0, rect.width > 0, rect.height > 0 else { return capture }
        let k = v[2] / Double(size.width)
        (capture.viewport, capture.scroll) = (.init(v[2], v[3]), .init(v[0], v[1]))
        capture.area = .init(x: Double(rect.minX) * k, y: Double(rect.minY) * k, width: Double(rect.width) * k, height: Double(rect.height) * k)
        return capture
    }

    /// EaselFiles.captureItem: the capture kept as `file`, at its size on the page, 640 points at most: under the title of a new
    /// easel, else below what `easel` holds.
    public static func item(_ file: String, width: Double, height: Double, source: Easel.Capture?, on easel: Easel?) -> Easel.Item {
        let bottom = easel.map { ($0.items.map { $0.frame.y + $0.frame.height }.max() ?? 160) + 40 } ?? 160
        let size = source?.area.map { ($0.width, $0.height) } ?? (width, height), k = min(1, 640 / max(size.0, size.1, 1))
        let frame = Easel.Rect(x: 120, y: bottom, width: size.0 * k, height: size.1 * k)
        guard var capture = source else { return .init(kind: .image(file: file), frame: frame) }
        capture.image = file
        return .init(kind: .capture(capture), frame: frame)
    }

    /// PageCommands.captureFileName.
    public static func fileName(_ date: Date, in zone: TimeZone = .current) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = zone
        f.dateFormat = "yyyy-MM-dd 'at' HH.mm.ss"
        return "Yor Capture \(f.string(from: date)).png"
    }

    /// Where `name` goes in the folder of the captures kept: two taken in the same second don't share a name (LibraryCaptures.save).
    public static func free(_ name: String, taken: (String) -> Bool) -> String {
        let stem = name.hasSuffix(".png") ? String(name.dropLast(4)) : name
        var free = stem + ".png", n = 2
        while taken(free) { (free, n) = ("\(stem) \(n).png", n + 1) }
        return free
    }

    // MARK: What the interface draws, as `desktop/ui/src/capture.json`

    struct Look: Encodable {
        struct Tones: Encodable { var fill, text, icon, divider, field, prompt, hover, hoverText: String }
        struct Menu: Encodable { var width, fieldTop, fieldHeight, fieldInset, fieldGap, row, sectionGap, bottom, gap, liftedGap, margin: Double; var easels: Int }
        /// Edit's card and its spring (CaptureEditorLayout, CaptureEditorMotion), and a text's band (Easel.CaptureText).
        struct Editor: Encodable { var veil, radius, inset, margin, bar, barHeight, stiffness, friction, seconds, text, padding, corner, placeholder: Double }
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
        var editor: Editor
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
        typealias E = CaptureEditorLayout
        typealias T = Easel.CaptureText
        return encoded(Look(
            dragThreshold: Double(C.dragThreshold), minimum: Double(C.minimumSize), clearance: Double(C.elementClearance), ring: Double(C.lensRing), radius: Double(C.lensInnerRadius),
            light: tones(false), dark: tones(true),
            menu: .init(width: Double(M.width), fieldTop: Double(M.fieldTop), fieldHeight: Double(M.fieldHeight), fieldInset: Double(M.fieldInset), fieldGap: Double(M.fieldGap), row: Double(M.rowHeight),
                        sectionGap: Double(M.sectionGap), bottom: Double(M.bottom), gap: Double(C.menuGap), liftedGap: Double(C.liftedMenuGap), margin: Double(C.menuMargin), easels: M.easelLimit),
            portrait: .init(canvas: Double(P.canvasWidth), page: Double(P.pageWidth), margin: Double(P.margin), frame: Double(P.frameWidth), rim: Double(P.rimWidth), frameRadius: Double(P.frameRadius),
                            pageRadius: Double(P.pageRadius), mark: Double(P.watermarkHeight), frameAlpha: Double(P.frameAlpha), rimAlpha: Double(P.rimAlpha), markAlpha: Double(P.watermarkAlpha), angle: P.gradientAngle,
                            stops: P.sliderStops.map(DesktopPortrait.css), size: box(O.size), button: box(O.button), preview: box(O.preview), toggle: box(O.watermarkSwitch), slider: box(O.slider),
                            previewPage: box(O.previewPage), previewRadius: Double(O.previewRadius), middle: Double(O.choiceMidY), website: Double(O.websiteDotX), dot: Double(O.dot), ring: Double(O.ring),
                            knob: Double(O.knob), previewFrame: Double(O.previewFrame)),
            editor: .init(veil: Double(E.veil), radius: Double(E.cornerRadius), inset: Double(E.toolbarInset), margin: Double(E.margin), bar: Double(E.toolbarWidth), barHeight: Double(EaselToolbarLayout.height),
                          stiffness: CaptureEditorMotion.stiffness, friction: CaptureEditorMotion.friction, seconds: CaptureEditorMotion.duration,
                          text: T.size, padding: Double(T.padding), corner: Double(T.cornerRadius), placeholder: Double(T.placeholderOpacity))))
    }

    /// ContentCapture's and PortraitCapture's own answers, which the interface's tests compare its to.
    public static var samples: String {
        struct Samples: Encodable {
            struct Beside: Encodable { var menu, lens, bounds, at: [Double] }
            struct Lifted: Encodable { var image, menu, bounds, at, menuAt: [Double] }
            struct Pixels: Encodable { var rect, page, image, at: [Double] }
            struct Framed: Encodable { var page, canvas, at, mark, preview: [Double]; var aspect: Double }
            struct Menu: Encodable { var easels: [String]; var typed: String; var room: Double; var shows: [[String]] }
            struct Card: Encodable { var picture, page, at: [Double] }
            /// Each corner: its place and how round it is.
            struct Band: Encodable { var lines: [[Double]]; var outlines: [[[Double]]] }
            var beside: [Beside], lifted: [Lifted], pixels: [Pixels], framed: [Framed], menus: [Menu], cards: [Card], bands: [Band]
            /// How far along the card is, by the time.
            var spring: [[Double]]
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
            },
            menus: [("", 2000), ("", 460), ("", 300), ("e", 2000), ("ides", 2000), ("9", 60)].map { typed, room in
                let easels = (1...10).map { CaptureMenuLayout.Destination(id: UUID(), title: "Ideas \($0)") }
                return .init(easels: easels.map(\.title), typed: typed, room: room, shows: shown(easels: easels, filter: typed, maxHeight: room).map { $0.map(\.title) })
            },
            cards: [CGSize(width: 400, height: 301), CGSize(width: 1800, height: 500), CGSize(width: 30, height: 20), CGSize(width: 700, height: 2400)].map {
                .init(picture: box($0), page: box(page.size), at: box(CaptureEditorLayout.card(pixels: $0, in: page.size)))
            },
            bands: [[(20, 100)], [(30, 80), (10, 120)], [(10, 120), (30, 80), (30.4, 79.4)], [(10, 60), (0, 0), (12, 50)], [(20, 60), (16, 68)]].map { (rows: [(Double, Double)]) in
                let lines = rows.enumerated().map { CGRect(x: $1.0, y: Double($0) * 29, width: $1.1, height: 29) }
                return .init(lines: lines.map(box), outlines: Easel.CaptureText.outlines(lines).map { $0.map { [Double($0.at.x), Double($0.at.y), Double($0.radius)] } })
            },
            spring: [0, 0.03, 0.09, 0.15, 0.27, 0.5].map { [$0, CaptureEditorMotion.progress(at: $0)] }))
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
