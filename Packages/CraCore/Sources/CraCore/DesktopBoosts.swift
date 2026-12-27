#if canImport(CoreGraphics)
import CoreGraphics
#endif
import Foundation

/// Boosts on Windows and Linux: Library ▸ Boosts' rows, what adding and sharing one says (BoostInstall), and the Mac's
/// measures for the interface, as `desktop/ui/src/boosts.json`. The editor is DesktopBoostEditor.
public enum DesktopBoosts {
    /// A row of Library ▸ Boosts (LibraryView.reload, LibraryBoostRow).
    public struct Row: Codable, Equatable, Sendable {
        public var id: UUID
        public var name: String
        public var host: String
        public var on: Bool
        /// Its switch is all there is to it (BuiltInBoosts).
        public var builtIn: Bool
        public var canShare: Bool
    }
    static func row(_ b: Boost) -> Row {
        .init(id: b.id, name: b.name, host: b.host, on: b.enabled, builtIn: BuiltInBoosts.isBuiltIn(b.id), canShare: SharedBoost(b).link != nil)
    }
    public static func rows(_ boosts: [Boost], query: String) -> [Row] {
        let needle = query.lowercased().trimmingCharacters(in: .whitespaces)
        let shown = needle.isEmpty ? boosts : boosts.filter { $0.name.lowercased().contains(needle) || $0.host.contains(needle) }
        return shown.sorted { $0.host < $1.host }.map(row)
    }
    public static func empty(any: Bool) -> (title: String, detail: String?) {
        any ? (L10n.tr("No matches"), nil) : (L10n.tr("Nothing Boosted Yet!"), L10n.tr("Type “New Boost” in the command bar on any site to make your own."))
    }

    /// The Site Control Center's Boosts section: the site's own, on or off.
    public static func onSite(_ url: String, _ boosts: [Boost]) -> [Row] { Boost.onSite(of: url, from: boosts).map(row) }

    // MARK: The page

    /// What a page at `url` gets (Boost.onPage): `previewing`, open in the editor, shows its look while it is off, and runs
    /// nothing. `engineTints`: the engine draws the tint, so the stylesheet leaves it out.
    public static func page(_ url: String, _ all: [Boost], previewing: UUID? = nil, engineTints: Bool) -> (css: String, js: String, tint: String?)? {
        let boosts = Boost.showing(on: url, from: all, previewing: previewing), on = Boost.applying(to: url, from: all)
        guard !boosts.isEmpty || !on.isEmpty else { return nil }
        return (boosts.map { stylesheet($0, engineTints: engineTints) }.joined(separator: "\n"), on.map(\.js).filter { !$0.isEmpty }.joined(separator: ";\n"),
                engineTints ? boosts.compactMap { $0.tint?.engineString }.last : nil)
    }

    /// Boost.fonts are the Mac's: where one is missing, its own kind of font comes in its place, not always a sans serif.
    static func kind(ofFont index: Int) -> String {
        switch Boost.fonts[index] {
        case "-apple-system", "ui-rounded": "system-ui"
        case "ui-serif", "Georgia", "Palatino", "Baskerville", "Didot", "American Typewriter", "Rockwell", "Times New Roman", "Charter", "Hoefler Text", "Luminari": "serif"
        case "ui-monospace", "Menlo", "PT Mono", "Courier": "monospace"
        case "Snell Roundhand", "SignPainter", "Apple Chancery": "cursive"
        default: "sans-serif"
        }
    }
    static func family(_ index: Int) -> String { "\"\(Boost.fonts[index])\", \(kind(ofFont: index))" }
    static func stylesheet(_ boost: Boost, engineTints: Bool) -> String {
        var look = boost
        look.css = ""
        var css = look.stylesheet(engineTints: engineTints)
        if let font = boost.font, Boost.fonts.indices.contains(font) {
            css = css.replacingOccurrences(of: "\"\(Boost.fonts[font])\", sans-serif", with: family(font))
        }
        return [css, boost.css].filter { !$0.isEmpty }.joined(separator: "\n")
    }

    // MARK: BoostInstall

    public static func isLink(_ url: String) -> Bool { url.lowercased().hasPrefix(SharedBoost.installScheme + ":") }

    /// What a `cra-boost:` link asks; `boost`: what a yes adds, nil when there is nothing to add.
    public static func offer(_ link: String, boosts: [Boost], boostsOn: Bool) -> (dialog: DesktopDialog, boost: Boost?) {
        guard let shared = SharedBoost.from(link: link) else {
            return (.init(title: L10n.tr("This Boost Link Doesn’t Work"), message: L10n.tr("It may have been cut short when it was copied.")), nil)
        }
        let problems = shared.problems
        guard problems.isEmpty else { return (.init(title: L10n.tr("Cra Can’t Add “\(shared.name)”"), message: problems.joined(separator: "\n")), nil) }
        let existing = boosts.first { $0.host == shared.host && $0.name == shared.name && !BuiltInBoosts.isBuiltIn($0.id) }
        var message = shared.about.map { $0 + "\n\n" } ?? ""
        message += L10n.tr("It changes how \(shared.host) looks. No code runs.")
        if !boostsOn { message += " " + L10n.tr("Boosts are turned off; adding this turns them on.") }
        if existing != nil { message += "\n\n" + L10n.tr("You already have a Boost by this name for \(shared.host); this replaces it.") }
        var boost = shared.boost()
        if let existing { boost.id = existing.id }
        return (.init(title: L10n.tr("Add the “\(shared.name)” Boost to \(shared.host)?"), message: message,
                      actions: [DialogAction(existing == nil ? L10n.tr("Add Boost") : L10n.tr("Replace Boost")), .cancel]), boost)
    }

    /// Share Boost…: the link to copy, if there is one, and what the toast says.
    public static func share(_ boost: Boost) -> (link: String?, toast: String) {
        let shared = SharedBoost(boost)
        guard let link = shared.link else { return (nil, shared.isEmpty ? L10n.tr("This Boost Doesn’t Change Anything Yet") : L10n.tr("This Boost Can’t Be Shared")) }
        return (link, boost.js.isEmpty ? L10n.tr("Copied Boost URL") : L10n.tr("Copied Boost URL, Without Its JavaScript"))
    }

    // MARK: The interface's measures

    /// BoostEditor.swift's, ZapShelf.swift's and LibraryBoostRow.swift's; the test compares them.
    struct Look: Encodable {
        /// `at`: its place in Boost.fonts, which a Boost keeps.
        struct Font: Encodable { var name: String; var family: String; var at: Int }
        struct Choice: Encodable { var value: Double; var title: String }
        struct Spark: Encodable { var x, y, radius, start, life: Double }
        var width = 183.0, codeWidth = 480.0, height = 588.0, right = 10.0, top = 215.0, corner = 12.0
        var openScale = BoostEditorMotion.openScale, open = BoostEditorMotion.openDuration, widen = BoostEditorMotion.widenDuration, narrow = BoostEditorMotion.narrowDuration
        var ease = [BoostEditorMotion.easeOut.0, BoostEditorMotion.easeOut.1, BoostEditorMotion.easeOut.2, BoostEditorMotion.easeOut.3]
        var panel = css(BoostEditorLook.panel), header = css(BoostEditorLook.header), button = css(BoostEditorLook.button), buttonHover = css(BoostEditorLook.buttonHover)
        var done = css(BoostEditorLook.done), doneHover = css(BoostEditorLook.doneHover), fontPicked = css(BoostEditorLook.fontPicked), fontHover = css(BoostEditorLook.fontHover)
        var wheel = 147.0, big = BoostWheel.bigHandleRadius, small = BoostWheel.smallHandleRadius
        /// CSS turns from 12 o'clock, the wheel from 3.
        var ring = "conic-gradient(from 90deg, " + BoostWheel.ringGradient.map { "\(css(RGB($0.1, $0.2, $0.3))) \(short($0.0 * 100))%" }.joined(separator: ", ") + ")"
        var metal = "conic-gradient(from 270deg, " + [0.85, 0.22, 0.37, 0.37, 0.37, 0.64, 0.87, 0.85, 0.85].map { css(RGB($0, $0, $0)) }.joined(separator: ", ") + ")"
        var fonts = Boost.editorFontIndices.map { Font(name: fontName($0), family: family($0), at: $0) }
        var sizes = DesktopBoostEditor.sizes.map { Choice(value: $0, title: $0 == 1 ? L10n.key("Original") : DesktopBoostEditor.label($0)) }
        var cases = Boost.TextCase.allCases.map(\.title)
        var shelf = BoostZap.shelfHeight, cell = BoostZap.cellSide, inset = BoostZap.inset, cellGap = BoostZap.cellGap, cellCorner = BoostZap.cellCornerRadius, glyph = BoostZap.glyphSize
        var unzapGap = BoostZap.unzapHintGap, pillGap = BoostZap.restorePillGap, pill = BoostZap.restorePillHeight, doneWidth = BoostZap.doneSize.width
        var sparkPeriod = BoostSparks.period, sparks = BoostSparks.sparks.map { Spark(x: $0.x, y: $0.y, radius: $0.radius, start: $0.start, life: $0.life) }
    }
    static func short(_ v: Double) -> String { String(format: "%g", v) }
    static func css(_ s: BoostEditorLook.Shade) -> String { "rgb(\(s.r) \(s.g) \(s.b))" }
    static func css(_ c: RGB) -> String { DesktopPalette.css(c) }
    static func css(_ c: BoostWheel.HSB) -> String {
        let (r, g, b) = SpaceTheme.rgb(h: c.hue, s: c.saturation, v: c.brightness)
        return css(RGB(r, g, b))
    }
    /// BoostFontCell.name.
    static func fontName(_ index: Int) -> String {
        switch Boost.fonts[index] {
        case "-apple-system": L10n.key("System")
        case "ui-rounded": L10n.key("Rounded")
        case "ui-serif": L10n.key("Serif")
        case "ui-monospace": L10n.key("Monospace")
        case let family: family
        }
    }
    public static var json: String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .prettyPrinted, .withoutEscapingSlashes]
        return String(decoding: (try? encoder.encode(Look())) ?? Data(), as: UTF8.self) + "\n"
    }
}

/// The Boost editor's state (BoostEditorModel): the boost, its steps back, and what its panel shows.
public struct DesktopBoostEditor: Equatable, Sendable {
    static let sizes = [0.8, 0.9, 1, 1.1, 1.25, 1.5]
    /// BoostEditor.sizeLabel, said when Shuffle picked another size.
    public var sizeLabel: String { Self.label(boost.textScale) }
    static func label(_ size: Double) -> String { PageZoomSteps.label(level: PageZoomSteps.level(factor: size)) }

    public private(set) var boost: Boost
    public private(set) var history: [Boost] = []
    public private(set) var code = false
    public private(set) var js = false
    public private(set) var zapping = false
    public private(set) var picking = false
    public var devTools = false
    /// The wheel's handle under the press.
    private var grabbed: BoostWheel.Handle?
    /// The code on show, in its colours, and what can follow the caret (BoostTextView).
    private var spans: [Int] = []
    private var choices: Choices?

    public init(_ boost: Boost) { self.boost = boost }

    /// One step of the editor, undoable.
    public mutating func change(_ edit: (inout Boost) -> Void) {
        history.append(boost)
        edit(&boost)
    }

    /// `action` done to the boost, with its text, its number or a place on the wheel from its middle. False: there is no such step.
    public mutating func edit(_ action: String, text: String? = nil, n: Int? = nil, x: Double? = nil, y: Double? = nil) -> Bool {
        switch action {
        case "undo":
            guard let last = history.popLast() else { return false }
            boost = last
        case "shuffle":
            change { $0.shuffleAppearance() }
        case "reset": change { $0 = Boost(id: $0.id, host: $0.host, name: $0.name) }
        case "invert": change { $0.invert.toggle() }
        case "colors": change { ($0.hue, $0.strength, $0.darkHue, $0.invert, $0.contrast, $0.brightness, $0.saturation) = (0, 0, BoostWheel.accentOffset, false, 50, 50, 50) }
        case "contrast", "brightness", "saturation":
            guard let x, (0...100).contains(x) else { return false }
            let slider: WritableKeyPath<Boost, Double> = action == "contrast" ? \.contrast : action == "brightness" ? \.brightness : \.saturation
            change { $0[keyPath: slider] = x }
        case "font":
            guard let n, Boost.fonts.indices.contains(n) else { return false }
            change { $0.font = $0.font == n ? nil : n }
        case "size":
            guard let n, Self.sizes.indices.contains(n) else { return false }
            change { $0.textScale = Self.sizes[n] }
        case "nextSize": change { $0.cycleSize() }
        case "nextCase": change { $0.cycleCase() }
        case "case":
            guard let n, Boost.TextCase.allCases.indices.contains(n) else { return false }
            change { $0.textCase = Boost.TextCase.allCases[n] }
        case "rename":
            guard let text, !text.isEmpty else { return false }
            change { $0.name = text }
        // Typing isn't a step of its own.
        // `n`: the caret after it, to be told what can follow.
        case "css", "js":
            if action == "css" { boost.css = text ?? "" } else { boost.js = text ?? "" }
            colour()
            suggest(at: n)
        case "suggest": suggest(at: n)
        case "press", "drag":
            guard let x, let y else { return false }
            let at = CGPoint(x: x, y: y), handles = BoostWheel.handles(hue: boost.hue, strength: boost.strength, darkHue: boost.darkHue)
            if action == "press" { grabbed = BoostWheel.grabbedHandle(at: at, big: handles.big, small: handles.small) }
            guard let grabbed else { return false }
            if grabbed == .small { change { $0.darkHue = BoostWheel.darkHue(pickedAt: at, hue: $0.hue) } } else { change { ($0.hue, $0.strength) = BoostWheel.pick(at) } }
        case "release": grabbed = nil
        case "unzap":
            guard let n, boost.zapped.indices.contains(n) else { return false }
            let selector = boost.zapped[n]
            change { $0.unzap(selector) }
        default: return false
        }
        return true
    }

    public mutating func zap(_ selectors: [String]) {
        if !selectors.isEmpty { change { b in selectors.forEach { b.zap($0) } } }
    }
    /// Zap and the picker end each other; Back ends the picker.
    public mutating func zapping(_ on: Bool) { (zapping, picking) = (on, on ? false : picking) }
    public mutating func picking(_ on: Bool) { (picking, zapping) = (on, on ? false : zapping) }
    /// Back forgets the script's tab, as the Mac's.
    public mutating func show(code on: Bool) { (code, picking, js, choices) = (on, on ? picking : false, on && js, nil); colour() }
    public mutating func show(js on: Bool) { (js, choices) = (on, nil); colour() }

    private var language: BoostCode { js ? .js : .css }
    private var source: String { js ? boost.js : boost.css }
    private mutating func colour() {
        spans = code ? language.spans(source).flatMap { [Self.kinds.firstIndex(of: $0.kind) ?? 0, $0.range.location, NSMaxRange($0.range)] } : []
    }
    private mutating func suggest(at caret: Int?) {
        choices = nil
        guard code, let caret, (0...source.utf16.count).contains(caret) else { return }
        let before = (source as NSString).substring(to: caret), rows = language.suggestions(before)
        if !rows.isEmpty { choices = Choices(at: caret, prefix: language.prefix(before), rows: rows) }
    }
    /// The interface has a colour for each, in this order.
    static let kinds: [BoostCode.Kind] = [.comment, .string, .hex, .number, .property, .selector, .keyword]
    public struct Choices: Encodable, Equatable, Sendable { public var at: Int; public var prefix: String; public var rows: [String] }

    /// BoostStyle.sizeColor, and Case's label: what Size and Case say once they change something.
    var sizeSays: Says? {
        let s = boost.textScale
        return s == 1 ? nil : Says(text: sizeLabel, colour: s < 1 ? "#2500EB" : s < 1.25 ? Self.orange : s < 1.5 ? Self.vermilion : Self.red)
    }
    var caseSays: Says? {
        switch boost.textCase {
        case .none: nil
        case .upper: Says(text: "AA", colour: Self.orange)
        case .lower: Says(text: "aa", colour: Self.vermilion)
        case .capitalize: Says(text: "Aa", colour: Self.red)
        }
    }
    static let (orange, vermilion, red) = ("#FFA012", "#FF631E", "#FF201D")
    public struct Says: Encodable, Equatable, Sendable { public var text, colour: String }

    /// As the interface draws it.
    public struct State: Encodable, Equatable, Sendable {
        /// The wheel's handles from its middle, how far the line goes clockwise from the big one, and their colours and hairlines.
        public struct Wheel: Encodable, Equatable, Sendable {
            public var big, small: [Double]
            public var sweep: Double
            public var tinted: Bool
            public var tint, accent, tintRim, accentRim: String
        }
        public var id: UUID
        public var name, host: String
        public var canUndo, canShare: Bool
        public var wheel: Wheel
        public var invert, plain: Bool
        public var contrast, brightness, saturation: Double
        public var font: Int?
        public var zapped: [String]
        public var zapping, picking, devTools, code, js: Bool
        public var text: String
        public var size, letters: Says?
        /// What Code has in it, in its button.
        public var written: String
        /// A kind, where it starts and where it ends, for each of the code's coloured parts.
        public var spans: [Int]
        public var choices: Choices?
    }
    public var state: State {
        let b = boost, h = BoostWheel.handles(hue: b.hue, strength: b.strength, darkHue: b.darkHue)
        let strength = !b.colorsUntouched && b.strength == 0 ? BoostWheel.restRadius / BoostWheel.maxRadius : b.strength
        let tint = BoostWheel.tint(hue: b.hue, strength: strength), accent = BoostWheel.accent(hue: b.hue, strength: strength, darkHue: b.darkHue)
        // ColorWheel.rim.
        func rim(_ c: BoostWheel.HSB) -> String { DesktopBoosts.css(BoostWheel.HSB(c.hue, c.saturation * 0.2, min(1, c.brightness + 0.65 * (1 - c.brightness)))) }
        return .init(id: b.id, name: b.name, host: b.host, canUndo: !history.isEmpty, canShare: SharedBoost(b).link != nil,
                     wheel: .init(big: [h.big.x, h.big.y].map(Double.init), small: [h.small.x, h.small.y].map(Double.init), sweep: BoostWheel.connectorSweep(big: h.big, small: h.small),
                                  tinted: !b.colorsUntouched, tint: DesktopBoosts.css(tint), accent: DesktopBoosts.css(accent), tintRim: rim(tint), accentRim: rim(accent)),
                     invert: b.invert, plain: b.colorsUntouched, contrast: b.contrast, brightness: b.brightness, saturation: b.saturation, font: b.font,
                     zapped: b.zapped, zapping: zapping, picking: picking, devTools: devTools, code: code, js: js, text: source,
                     size: sizeSays, letters: caseSays, written: [b.css.isEmpty ? nil : "CSS", b.js.isEmpty ? nil : "JS"].compactMap { $0 }.joined(separator: " + "), spans: spans, choices: choices)
    }
}

/// The Zap shelf's colours (ZapShelfColors.current): `toolbar` is the page's own bar colour.
public struct DesktopZapShelf: Encodable, Equatable, Sendable {
    public var bar, separator, cream, creamHover, ink, text: String
    public init(theme: SpaceTheme, toolbar: String?) {
        let shade = HexColor.components(toolbar ?? "#FFFFFF").map { RGB($0.r, $0.g, $0.b) } ?? .white
        let dark = 0.299 * shade.r + 0.587 * shade.g + 0.114 * shade.b < 0.5, light = theme.tintedLight
        let ink = theme.isDark ? theme.shadedDark.clamped.mixed(with: .black, 0.7) : SpaceTheme.ink(theme.paletteSource ?? "#DDDDDD")
        (bar, separator) = (DesktopPalette.css(shade), dark ? "rgb(255 255 255 / 0.1)" : "rgb(0 0 0 / 0.1)")
        (cream, creamHover, self.ink) = (DesktopPalette.css(light), DesktopPalette.css(light.clamped.mixed(with: .black, 0.105)), DesktopPalette.css(ink))
        text = dark ? DesktopPalette.css(RGB.white.mixed(with: light.clamped, 0.3)).replacingOccurrences(of: ")", with: " / 0.9)") : self.ink
    }
}
private extension RGB {
    /// Arc's tones can leave 0...1 (extended sRGB): the colour the screen shows.
    var clamped: RGB { RGB(min(1, max(0, r)), min(1, max(0, g)), min(1, max(0, b))) }
}

extension DesktopDialog {
    /// BoostEditorView.rename and delete.
    public static func renameBoost(_ name: String) -> DesktopDialog {
        .init(title: L10n.tr("Rename this Boost"), actions: [DialogAction(L10n.tr("Rename")), .cancel], icon: .none, input: name, top: 54.5, inputSpacing: 24, buttonSpacing: 21.5)
    }
    public static func deleteBoost(host: String) -> DesktopDialog {
        .init(title: L10n.tr("Delete this Boost?"), message: L10n.tr("Its changes to \(host) go away."), actions: [DialogAction(L10n.tr("Delete"), role: .destructive), .cancel])
    }
}
