import Foundation

/// An easel open on Windows or Linux: what the Mac's canvas keeps (EaselSheetView), moved by what the interface tells of the
/// pointer, the keyboard and the size of a text. The shell keeps its file; the interface draws `state` and scrolls by itself.
public struct DesktopEaselEditor: Sendable {
    /// What the pointer or a key did, in the canvas's own points.
    public struct Event: Decodable, Sendable {
        public var act: String
        public var x, y: Double?
        public var clicks: Int?
        /// Ctrl or Shift: adds to the picks. Ctrl: doesn't snap. Shift: keeps the proportions.
        public var extend, free, keep: Bool?
        /// The left edge in view, and how many pixels a canvas point takes.
        public var edge, scale: Double?
        /// What is in view.
        public var view: Easel.Rect?
        public var item: UUID?
        public var text: String?
        /// A text as the interface measured it: its longest line unwrapped, and its height wrapped in its box.
        public var longest, height: Double?
        /// A stroke, x and y in turn.
        public var points: [Double]?
        public var n: Int?
        /// A picture pasted or dropped: its bytes in base64 (`text`), and its size.
        public var width: Double?
        /// The window's place of a right click, for the menu.
        public var at: [Double]?
        public init(_ act: String, x: Double? = nil, y: Double? = nil) { (self.act, self.x, self.y) = (act, x, y) }
    }

    /// What the shell does for it.
    public enum Effect: Equatable, Sendable {
        case open(String)
        case pickPicture
        /// "Replace this screenshot with the live website?"
        case askLive(UUID)
        case askAltText(UUID)
        /// A click on a live page, in its own points.
        case clickLive(UUID, Easel.Point)
        case copy(cutting: Bool)
        case paste
        /// These pictures again, under new names.
        case copyPictures([Copy])
        case copyText(String)
        case toggleGuides
    }
    public struct Copy: Equatable, Sendable { public var from, to: String }

    public private(set) var document: Easel
    public private(set) var history = EaselHistory()
    public private(set) var tool = Easel.Tool.pointer
    public private(set) var picked: [UUID] = [] { didSet { if !picked.isEmpty { titlePicked = false } } }
    /// The title is being typed in: the pill acts on it.
    public private(set) var titlePicked = false
    /// The text box being typed in.
    public private(set) var typing: UUID?
    /// Goes up with each change to keep in the file; a drag counts once, as it ends.
    public private(set) var changes = 0
    /// What is in view: where a picture or a link goes.
    public var view = Easel.Rect(x: 0, y: 0, width: 800, height: 600)
    /// The home sheet, as wide as the canvas at actual size.
    public private(set) var home = Easel.home(width: 800)
    public private(set) var menu: Menu?
    public private(set) var zoom: Zoom?

    private var start: Easel.Point?
    private var before: Easel?
    private var band: Easel.Rect?
    private var bandBefore: [UUID] = []
    private var extending = false
    private var soloOnUp: UUID?
    private var resizing: (corner: Easel.Corner, from: Easel.Rect)?
    private var preview: Easel.Item?
    /// Outline was the last pick in this editor, for the shapes drawn next (#2154).
    private var drawsOutlined = false
    private var guides: [Easel.Guide] = []
    private var spaceLine: Double?
    private var spaceDrag: (from: Double, before: Easel, now: Double)?
    /// A whole typing session is one undo step.
    private var typed = false

    /// The capture's editor (Capture ▸ Edit, `EaselSheetView.editsImage`): no title, no space handle, and texts in white on a band.
    public let onCapture: Bool

    public init(_ document: Easel, onCapture: Bool = false) { (self.document, self.onCapture) = (document, onCapture) }

    public var selected: UUID? { picked.count == 1 ? picked[0] : nil }
    private func item(_ id: UUID?) -> Easel.Item? { id.flatMap { id in document.items.first { $0.id == id } } }

    // MARK: Changes

    private mutating func commit(_ name: String, record: Bool = true, _ change: (inout Easel) -> Void) {
        let was = document
        change(&document)
        guard document != was else { return }
        if record { history.record(was, name) }
        changes += 1
    }

    private mutating func show(_ easel: Easel) {
        document = easel
        let ids = Set(easel.items.map(\.id))
        picked = picked.filter(ids.contains)
        if let id = typing, !ids.contains(id) { typing = nil }
        changes += 1
    }

    /// The easel as changed elsewhere (sync): nothing before it can be undone.
    public mutating func replace(with easel: Easel) {
        history = EaselHistory()
        endDrag()
        show(easel)
    }

    private mutating func endDrag() {
        (start, before, band, soloOnUp, resizing, preview, spaceDrag) = (nil, nil, nil, nil, nil, nil, nil)
        guides = []
    }

    public mutating func setLive(_ live: Bool, _ id: UUID) {
        guard let i = document.items.firstIndex(where: { $0.id == id }), case .capture(var c) = document.items[i].kind else { return }
        c.live = live ? true : nil
        commit(live ? "Show Live Website" : "Show Screenshot") { $0.items[i].kind = .capture(c) }
    }

    public mutating func setAltText(_ text: String, _ id: UUID) {
        guard let i = document.items.firstIndex(where: { $0.id == id }) else { return }
        let text = text.trimmingCharacters(in: .whitespacesAndNewlines)
        commit("Edit Alt Text") { $0.items[i].altText = text.isEmpty ? nil : text }
    }

    // MARK: What is put on it

    private var middle: Easel.Point { .init(view.x + view.width / 2, view.y + view.height / 2) }

    /// A picture kept as `file`, `width` by `height` pixels: 420 points at most, picked.
    public mutating func addPicture(_ file: String, width: Double, height: Double, at point: Easel.Point? = nil) {
        guard Easel.isPlainFileName(file), width > 0, height > 0, width.isFinite, height.isFinite else { return }
        let k = min(1, 420 / max(width, height, 1)), at = point ?? middle
        let item = Easel.Item(kind: .image(file: file), frame: .init(x: at.x - width * k / 2, y: at.y - height * k / 2, width: width * k, height: height * k))
        commit("Add Image") { $0.items.append(item) }
        picked = [item.id]
    }

    /// A link card, filled in later with `fill`.
    @discardableResult
    public mutating func addLink(_ url: String, title: String? = nil, at point: Easel.Point? = nil) -> UUID {
        let size = Easel.linkCardSize, at = point ?? middle
        let item = Easel.Item(kind: .link(.init(url: url, title: title)), frame: .init(x: at.x - size.width / 2, y: at.y - size.height / 2, width: size.width, height: size.height))
        commit("Add Link") { $0.items.append(item) }
        picked = [item.id]
        return item.id
    }

    /// Not a step of its own: the one that added it covers it.
    public mutating func fill(_ id: UUID, with meta: EaselLinkMetadata?, image: String?, icon: String?) {
        guard let i = document.items.firstIndex(where: { $0.id == id }), case .link(var link) = document.items[i].kind else { return }
        link.title = meta?.title ?? link.title
        link.summary = meta?.summary
        link.image = image ?? link.image
        link.icon = icon ?? link.icon
        commit("", record: false) { $0.items[i].kind = .link(link) }
    }

    /// A part of a page, captured.
    public mutating func insert(_ item: Easel.Item) {
        commit("Add Capture") { $0.items.append(item) }
        picked = [item.id]
    }

    /// The picked items, bottom to top, and the words another program takes of one alone.
    public var copied: (items: [Easel.Item], text: String?) {
        let items = document.items.filter { picked.contains($0.id) }
        guard items.count == 1 else { return (items, nil) }
        return switch items[0].kind {
        case .link(let l): (items, l.url)
        case .text(let s, _): (items, s)
        default: (items, nil)
        }
    }

    /// Items copied on `easel`, with the pictures to bring from it.
    public mutating func paste(_ items: [Easel.Item], from easel: UUID) -> [Copy] {
        let items = items.filter { Easel.files(of: $0).allSatisfy(Easel.isPlainFileName) }
        guard !items.isEmpty else { return [] }
        var copies: [Copy] = [], shift: Easel.Point?
        // Beside its original where that is; on another easel, in view.
        if let box = Easel.bounds(of: items.map(\.frame)), easel != document.id || !Self.meet(view, box) {
            shift = .init(middle.x - box.width / 2 - box.x, middle.y - box.height / 2 - box.y)
        }
        let pasted = items.map { item in
            var copy = shift.map { Easel.copy(of: item, offset: 0).moved(by: $0) } ?? Easel.copy(of: item)
            // A capture's editor has no live pages.
            if onCapture, case .capture(var c) = copy.kind {
                (c.live, c.viewport, c.area) = (nil, nil, nil)
                copy.kind = .capture(c)
            }
            return easel == document.id ? copy : Self.renaming(copy, &copies)
        }
        commit("Paste") { $0.items.append(contentsOf: pasted) }
        picked = pasted.map(\.id)
        return copies
    }

    private static func meet(_ a: Easel.Rect, _ b: Easel.Rect) -> Bool { a.x < b.x + b.width && b.x < a.x + a.width && a.y < b.y + b.height && b.y < a.y + a.height }

    private static func renaming(_ item: Easel.Item, _ copies: inout [Copy]) -> Easel.Item {
        func carry(_ file: String) -> String {
            let to = UUID().uuidString + "." + (file.split(separator: ".").last.map(String.init) ?? "png")
            copies.append(.init(from: file, to: to))
            return to
        }
        var item = item
        switch item.kind {
        case .image(let f): item.kind = .image(file: carry(f))
        case .capture(var c): c.image = carry(c.image); item.kind = .capture(c)
        case .link(var l): l.image = l.image.map(carry); l.icon = l.icon.map(carry); item.kind = .link(l)
        default: break
        }
        return item
    }

    private mutating func duplicate() -> [Effect] {
        var copies: [Copy] = []
        let made = document.items.filter { picked.contains($0.id) }.map { Self.renaming(Easel.copy(of: $0), &copies) }
        guard !made.isEmpty else { return [] }
        commit("Duplicate") { $0.items.append(contentsOf: made) }
        picked = made.map(\.id)
        return copies.isEmpty ? [] : [.copyPictures(copies)]
    }

    public mutating func deletePicked() {
        let ids = picked
        guard !ids.isEmpty else { return }
        picked = []
        typing = nil
        commit("Delete") { $0.items.removeAll { ids.contains($0.id) } }
    }

    // MARK: What happened

    /// Nil: there is no such act, or not now.
    public mutating func run(_ e: Event, guides usesGuides: Bool = true) -> [Effect]? {
        if let v = e.view, [v.x, v.y, v.width, v.height].allSatisfy(\.isFinite) { view = v }
        let p = e.x.flatMap { x in e.y.map { Easel.Point(x, $0) } }
        guard p.map({ $0.x.isFinite && $0.y.isFinite }) ?? true else { return nil }
        switch e.act {
        // `width`: the canvas's own at rest, which the home sheet has.
        case "view":
            if onCapture { home = view } else if let width = e.width, width.isFinite { home = Easel.home(width: max(width, 300)) }
        case "press": return p.map { press($0, e) }
        case "drag": return p.map { drag($0, e, usesGuides); return [] }
        case "release": return p.map { release($0); return [] }
        case "cancel":
            if let was = spaceDrag?.before ?? before { document = was }
            endDrag()
        case "stroke": return stroke(e.points ?? [])
        // Near the left edge, where the space handle is; `leave` once away from it.
        case "hover": spaceLine = p.flatMap { !onCapture && tool == .pointer && Easel.SpaceHandle.reaches(x: $0.x, edge: e.edge ?? 0, scale: e.scale ?? 1) ? $0.y : nil }
        case "leave": spaceLine = nil
        case "tool":
            guard let next = e.text.flatMap(Easel.Tool.init) else { return nil }
            return pick(next)
        case "duplicate": return duplicate()
        case "key": return key(e.text ?? "")
        case "undo":
            typing = nil
            guard let back = history.undo(document) else { return nil }
            show(back)
        case "redo":
            guard let next = history.redo(document) else { return nil }
            show(next)
        case "all":
            typing = nil
            picked = document.items.map(\.id)
        case "copy": return picked.isEmpty ? nil : [.copy(cutting: false)]
        case "cut": return picked.isEmpty ? nil : [.copy(cutting: true)]
        // A text box or, with no item, the title takes the keyboard.
        case "focus":
            typed = false
            if let id = e.item {
                guard case .text? = item(id)?.kind else { return nil }
                (picked, typing) = ([id], id)
            } else { (picked, typing, titlePicked) = ([], nil, true) }
        case "finish":
            // A box left for another says so once that one has the keyboard.
            guard e.item == typing || e.item == nil else { return [] }
            if e.item != nil { typing = nil }
            typed = false
            if e.item == nil { titlePicked = false }
        case "type": return type(e)
        case "title":
            recordTyping()
            let name = e.text ?? ""
            commit("", record: false) { $0.title = name.isEmpty ? L10n.tr("Untitled Easel") : name }
        case "fit": return fit(e)
        case "style": return style()
        case "size": return size(by: Double(e.n ?? 0))
        case "shade":
            guard let shade = e.text.flatMap(Easel.Shade.init), !picked.isEmpty else { return nil }
            let ids = picked
            commit("Change Color") { for i in $0.items.indices where ids.contains($0.items[i].id) { ($0.items[i].shade, $0.items[i].color) = (shade, nil) } }
        case "outline":
            let outlined = e.free == true
            guard offersFill, picker?.outlined != outlined else { return nil }
            let ids = picked
            drawsOutlined = outlined
            commit("Change Fill") { for i in $0.items.indices where ids.contains($0.items[i].id) { $0.items[i].outlined = outlined ? true : nil } }
        case "menu":
            guard let p, let at = e.at, at.count == 2 else { return nil }
            if let hit = document.item(at: p) { if !picked.contains(hit.id) { picked = [hit.id] } } else { picked = [] }
            menu = .init(n: (menu?.n ?? 0) + 1, x: at[0], y: at[1], groups: rows(usesGuides: usesGuides))
        case "choose": return choose(e.text ?? "")
        case "link":
            guard let url = e.text.flatMap(Easel.webAddress) else { return nil }
            addLink(url, at: p)
        case "zoomIn", "zoomOut", "resetZoom": zoom = .init(n: (zoom?.n ?? 0) + 1, to: e.act)
        default: return nil
        }
        return []
    }

    private mutating func pick(_ next: Easel.Tool) -> [Effect] {
        guard next != .image else { return [.pickPicture] }
        (tool, spaceLine) = (next, nil)
        return []
    }

    private mutating func key(_ key: String) -> [Effect]? {
        switch key {
        case "Backspace", "Delete":
            guard !picked.isEmpty else { return nil }
            deletePicked()
        case "Escape":
            guard !picked.isEmpty || tool != .pointer || titlePicked else { return nil }
            (picked, titlePicked, tool) = ([], false, .pointer)
        default:
            guard let next = Easel.Tool.picked(byKey: key) else { return nil }
            return pick(next)
        }
        return []
    }

    private mutating func press(_ p: Easel.Point, _ e: Event) -> [Effect] {
        (typing, titlePicked, typed) = (nil, false, false)
        endDrag()
        start = p
        if tool == .pointer, !onCapture, Easel.SpaceHandle.reaches(x: p.x, edge: e.edge ?? -.infinity, scale: e.scale ?? 1) {
            (picked, spaceLine, start) = ([], nil, nil)
            spaceDrag = (p.y, document, p.y)
            return []
        }
        switch tool {
        case .text:
            startText(at: p, e)
            tool = .pointer
            return []
        case .pointer: break
        default: return []
        }
        let clicks = e.clicks ?? 1, hit = document.item(at: p)
        extending = e.extend == true
        if extending {
            picked = Easel.picked(picked, click: hit?.id, extend: true)
            if let hit { if !picked.contains(hit.id) { start = nil } } else { (band, bandBefore) = (.init(from: p, to: p), picked) }
            return []
        }
        if let item = item(selected), Easel.resizes(item.kind), let corner = Easel.corner(of: item.frame, at: p, kind: item.kind) {
            resizing = (corner, item.frame)
            return []
        }
        if Easel.startsText(clickCount: clicks, tool: tool, onItem: hit != nil, extending: false) {
            startText(at: p, e)
            return []
        }
        guard let hit else {
            (picked, band, bandBefore) = ([], .init(from: p, to: p), [])
            return []
        }
        switch hit.kind {
        case .capture(let c):
            if let button = Easel.captureBarButton(at: p, c, card: hit.frame) {
                start = nil
                switch button {
                case .open: return [.open(c.url)]
                case .showLive: return [.askLive(hit.id)]
                case .showScreenshot: setLive(false, hit.id); return []
                }
            }
        case .link(let l):
            if Self.linkChip(hit.frame).contains(p) {
                start = nil
                return [.open(l.url)]
            }
        default: break
        }
        if clicks == 1, hit.id == selected, case .capture(let c) = hit.kind, c.live == true, let area = c.area, hit.frame.width > 0 {
            let k = area.width / hit.frame.width
            return [.clickLive(hit.id, .init((p.x - hit.frame.x) * k, (p.y - hit.frame.y) * k))]
        }
        if clicks == 1, picked.count > 1, picked.contains(hit.id) { soloOnUp = hit.id }
        picked = Easel.picked(picked, click: hit.id, extend: false)
        guard clicks == 2 else { return [] }
        (picked, start, soloOnUp) = ([hit.id], nil, nil)
        switch hit.kind {
        case .text: typing = hit.id
        case .link(let l): return [.open(l.url)]
        case .capture(let c): return [.open(c.url)]
        default: break
        }
        return []
    }

    /// EaselCards.linkChipRect: a link card's ↗.
    static func linkChip(_ r: Easel.Rect) -> Easel.Rect {
        .init(x: r.x + r.width - 17.5 - 36, y: r.y + r.height - min(Easel.linkBarHeight, r.height) / 2 - 18, width: 36, height: 36)
    }

    private mutating func drag(_ p: Easel.Point, _ e: Event, _ usesGuides: Bool) {
        if let space = spaceDrag {
            spaceDrag?.now = p.y
            document = space.before.makingSpace(at: space.from, by: p.y - space.from)
            return
        }
        guard let start else { return }
        guard tool == .pointer else {
            preview = Easel.Item.drawn(tool, from: start, to: p).map(outlinedAsLast)
            return
        }
        if band != nil {
            let now = Easel.Rect(from: start, to: p)
            band = now
            picked = Easel.picked(bandBefore, band: document.touching(now), extend: extending)
            return
        }
        guard !picked.isEmpty else { return }
        soloOnUp = nil
        if before == nil { before = document }
        if let r = resizing, let i = document.items.firstIndex(where: { $0.id == selected }) {
            if case .text(_, let size) = document.items[i].kind {
                guard let w = Easel.resizedText(r.from, corner: r.corner, to: p) else { return }
                // As tall as its text once the interface has measured it at this width.
                document.items[i].frame = .init(x: w.x, y: r.from.y, width: w.width, height: max(document.items[i].frame.height, Easel.textLineHeight(size: size)))
                document.items[i].fixedWidth = true
                return
            }
            document.items[i].frame = Easel.resized(r.from, corner: r.corner, to: p, keepRatio: Easel.keepsRatio(document.items[i].kind) || e.keep == true)
            return
        }
        guard let before else { return }
        let moved = before.moving(picked, by: .init(p.x - start.x, p.y - start.y), snap: usesGuides && e.free != true, within: home)
        (document, guides) = (moved.easel, moved.guides)
    }
    private mutating func release(_ p: Easel.Point) {
        defer { endDrag() }
        if let space = spaceDrag {
            guard space.before != document else { return }
            history.record(space.before, "Move")
            changes += 1
            return
        }
        switch tool {
        case .pointer:
            if let solo = soloOnUp, before == nil { picked = [solo] }
            if let before, before != document {
                history.record(before, resizing == nil ? "Move" : "Resize")
                changes += 1
            }
        case .freehand: break
        default:
            // A drag draws the box it spans; a click places Arc's 200 pt shape.
            guard let start, let item = Easel.shape(tool, from: start, to: p).map(outlinedAsLast) else { return }
            commit("Draw") { $0.items.append(item) }
            picked = [item.id]
            tool = .pointer
        }
    }

    /// A new circle or rectangle on a capture has the fill last picked there.
    private func outlinedAsLast(_ item: Easel.Item) -> Easel.Item {
        guard drawsOutlined, Easel.offersFill(to: [item.kind], editsImage: onCapture) else { return item }
        var item = item
        item.outlined = true
        return item
    }

    private var offersFill: Bool { Easel.offersFill(to: document.items.filter { picked.contains($0.id) }.map(\.kind), editsImage: onCapture) }

    private mutating func stroke(_ flat: [Double]) -> [Effect]? {
        guard tool == .freehand, flat.count >= 4, flat.count % 2 == 0, flat.allSatisfy(\.isFinite),
              let item = Easel.freehand(stride(from: 0, to: flat.count, by: 2).map { .init(flat[$0], flat[$0 + 1]) }) else { return nil }
        commit("Draw") { $0.items.append(item) }
        picked = []
        return []
    }

    // MARK: Text

    /// `e`: a capture's box is as wide as its placeholder, which the interface measured.
    private mutating func startText(at p: Easel.Point, _ e: Event) {
        let item = onCapture ? Easel.CaptureText.newText(at: p, placeholder: max(0, e.longest ?? 0), lineHeight: e.height.flatMap { $0 > 0 ? $0 : nil } ?? Easel.textLineHeight(size: Easel.CaptureText.size)) : Easel.newText(at: p)
        commit("Add Text") { $0.items.append(item) }
        (picked, typing, start) = ([item.id], item.id, nil)
    }

    private mutating func recordTyping() {
        if !typed { history.record(document, "Typing") }
        typed = true
    }

    private func fitted(_ item: Easel.Item, size: Double, longest: Double, height: Double) -> Easel.Rect {
        .init(x: item.frame.x, y: item.frame.y, width: Easel.textBoxWidth(item, longestLine: longest), height: onCapture ? height.rounded(.up) : Easel.textHeight(wrappedHeight: height, size: size))
    }

    /// CaptureEditorView.finish: nothing picked, and no box left empty.
    public mutating func finishCapture() {
        endDrag()
        (picked, typing, titlePicked, menu) = ([], nil, false, nil)
        document.items.removeAll { if case .text("", _) = $0.kind { true } else { false } }
    }

    private func measured(_ e: Event) -> (i: Int, text: String, size: Double, longest: Double, height: Double)? {
        guard let i = document.items.firstIndex(where: { $0.id == e.item }), case .text(let text, let size) = document.items[i].kind,
              let longest = e.longest, let height = e.height, longest.isFinite, height.isFinite, longest >= 0, height >= 0 else { return nil }
        return (i, text, size, longest, height)
    }

    private mutating func type(_ e: Event) -> [Effect]? {
        guard let text = e.text, let (i, was, size, longest, height) = measured(e) else { return nil }
        if text != was { recordTyping() }
        let frame = fitted(document.items[i], size: size, longest: longest, height: height)
        commit("", record: false) { ($0.items[i].kind, $0.items[i].frame) = (.text(text, size: size), frame) }
        return []
    }

    /// The interface's own fonts give a text another size than the Mac's: only what is shown changes, as the Mac's canvas fits
    /// its texts when it opens. The file has it with the next change of the person's.
    private mutating func fit(_ e: Event) -> [Effect]? {
        guard let (i, _, size, longest, height) = measured(e) else { return nil }
        document.items[i].frame = fitted(document.items[i], size: size, longest: longest, height: height)
        return []
    }

    private mutating func style() -> [Effect]? {
        if titlePicked { commit("Change Font") { $0.titleStyle = ($0.titleStyle ?? .standard).next }; return [] }
        guard let i = document.items.firstIndex(where: { $0.id == selected }), case .text = document.items[i].kind else { return nil }
        commit("Change Font") { $0.items[i].style = ($0.items[i].style ?? .standard).next }
        return []
    }

    private mutating func size(by step: Double) -> [Effect]? {
        if titlePicked { commit("Change Text Size") { $0.titleSize = min(96, max(14, ($0.titleSize ?? 34) + step)) }; return [] }
        guard let i = document.items.firstIndex(where: { $0.id == selected }), case .text(let text, let size) = document.items[i].kind else { return nil }
        commit("Change Text Size") { $0.items[i].kind = .text(text, size: min(96, max(10, size + step))) }
        return []
    }

    // MARK: Menus

    public struct Menu: Codable, Equatable, Sendable {
        public struct Row: Codable, Equatable, Sendable {
            public var action, title: String
            public var on, off: Bool?
            /// The letter Ctrl goes with.
            public var key: String?
            public var under: [Row]?
        }
        /// Goes up with each right click.
        public var n: Int
        public var x, y: Double
        public var groups: [[Row]]
    }
    public struct Zoom: Codable, Equatable, Sendable { public var n: Int; public var to: String }

    /// objectMenu, for what is picked, or canvasMenu. The clipboard isn't known before it is pasted.
    func rows(usesGuides: Bool) -> [[Menu.Row]] {
        let paste = Menu.Row(action: "paste", title: L10n.tr("Paste"), key: "V")
        guard !picked.isEmpty else {
            let now: Easel.Palette = document.palette == .chill ? .chill : .vibrant
            return [[paste], [.init(action: "", title: L10n.tr("Color Palette"), under: Easel.Palette.menu.map { .init(action: "palette:" + $0.rawValue, title: $0.title, on: $0 == now) })],
                    [.init(action: "guides", title: L10n.tr("Use Alignment Guides"), on: usesGuides)]]
        }
        var menu: [[Menu.Row]] = [
            [.init(action: "front", title: L10n.tr("Bring to Front"), off: document.isFront(picked) ? true : nil),
             .init(action: "back", title: L10n.tr("Send to Back"), off: document.isBack(picked) ? true : nil), .init(action: "delete", title: L10n.tr("Delete"))],
            [.init(action: "cut", title: L10n.tr("Cut"), key: "X"), .init(action: "copy", title: L10n.tr("Copy"), key: "C"), paste],
            [.init(action: "duplicate", title: L10n.tr("Duplicate"))],
        ]
        guard let item = item(selected) else { return menu }
        var own: [Menu.Row] = []
        switch item.kind {
        case .capture(let c):
            if c.canGoLive { own.append(c.live == true ? .init(action: "screenshot", title: L10n.tr("Show Screenshot")) : .init(action: "live", title: L10n.tr("Show Live Website"))) }
            own.append(.init(action: "captureURL", title: L10n.tr("Copy Capture URL")))
        case .image: own.append(.init(action: "altText", title: item.altText == nil ? L10n.tr("Add Alt Text…") : L10n.tr("Edit Alt Text…")))
        default: break
        }
        if Easel.canBeThumbnail(item.kind) {
            own.append(document.thumbnail == item.id ? .init(action: "noThumbnail", title: L10n.tr("Reset to Default Thumbnail")) : .init(action: "thumbnail", title: L10n.tr("Set as Easel Thumbnail")))
        }
        if !own.isEmpty { menu.append(own) }
        return menu
    }

    private mutating func choose(_ action: String) -> [Effect]? {
        let ids = picked
        switch action {
        case "paste": return [.paste]
        case "guides": return [.toggleGuides]
        case _ where action.hasPrefix("palette:"):
            guard let palette = Easel.Palette(rawValue: String(action.dropFirst(8))), Easel.Palette.menu.contains(palette) else { return nil }
            commit("Change Palette") { $0.palette = palette == .vibrant ? nil : palette }
            return []
        default: break
        }
        guard !ids.isEmpty else { return nil }
        switch action {
        case "front": commit("Bring to Front") { $0.bringToFront(ids) }
        case "back": commit("Send to Back") { $0.sendToBack(ids) }
        case "delete": deletePicked()
        case "cut", "copy": return [.copy(cutting: action == "cut")]
        case "duplicate": return duplicate()
        default:
            guard let id = selected, let item = item(id) else { return nil }
            switch action {
            case "live": return [.askLive(id)]
            case "screenshot": setLive(false, id)
            case "captureURL":
                guard case .capture(let c) = item.kind else { return nil }
                return [.copyText(CleanURL.withoutTrackers(c.url))]
            case "altText": return [.askAltText(id)]
            case "thumbnail": commit("Set Thumbnail") { $0.thumbnail = id }
            case "noThumbnail": commit("Reset Thumbnail") { $0.thumbnail = nil }
            default: return nil
            }
        }
        return []
    }

    // MARK: As the interface draws it

    /// An item with its colour, as SVG and CSS take it.
    public struct Drawn: Encodable, Equatable, Sendable {
        public struct Button: Encodable, Equatable, Sendable { public var name: String; public var title: String; public var at: Easel.Rect }
        public var id: UUID
        public var kind: String
        public var frame: Easel.Rect
        public var colour: String
        public var text: String?
        public var size: Double?
        public var style: Easel.FontStyle?
        /// The width of its text is its own, not its longest line's.
        public var fixed: Bool?
        /// A circle or rectangle without its fill.
        public var outlined: Bool?
        /// x and y in turn: an arrow with its two flares, or a stroke.
        public var points: [Double]?
        /// A picture's file, a capture's or a link card's.
        public var file: String?
        public var icon: String?
        public var alt: String?
        public var url: String?
        public var title: String?
        public var video, live: Bool?
        /// A capture's hover bar.
        public var buttons: [Button]?
    }
    public struct State: Encodable, Equatable, Sendable {
        public struct Line: Encodable, Equatable, Sendable { public var vertical: Bool; public var at, from, to: Double }
        /// The space handle: `line` while it only shows what it would move.
        public struct Space: Encodable, Equatable, Sendable { public var y: Double; public var line: Bool; public var moves: [UUID] }
        public struct Dot: Encodable, Equatable, Sendable { public var shade, colour, name: String; public var on: Bool? }
        public struct Picker: Encodable, Equatable, Sendable {
            public var box: Easel.Rect
            public var rows: [[Dot]]
            /// Filled and Outline show too, and whether the picks are outlined: nil when some are and some aren't.
            public var fills: Bool?
            public var outlined: Bool?
        }
        public var id: UUID
        public var title: String
        public var titleStyle: Easel.FontStyle?
        public var titleSize: Double
        public var items: [Drawn]
        public var tool: String
        public var picked: [UUID]
        public var resizes: Bool
        public var titlePicked: Bool
        public var typing: UUID?
        public var band: Easel.Rect?
        public var preview: Drawn?
        public var guides: [Line]
        public var space: Space?
        public var picker: Picker?
        public var look: DesktopEasels.Look
        public var menu: Menu?
        public var zoom: Zoom?
        /// It lies over a capture.
        public var capture: Bool?
    }

    public func state(dark: Bool) -> State {
        let y = spaceLine ?? spaceDrag?.now
        return .init(id: document.id, title: document.typedTitle, titleStyle: document.titleStyle, titleSize: document.titleSize ?? 34, items: document.items.map { shown($0, dark: dark) },
                     tool: tool.rawValue, picked: picked, resizes: item(selected).map { Easel.resizes($0.kind) } ?? false, titlePicked: titlePicked, typing: typing, band: band,
                     preview: preview.map { shown($0, dark: dark) },
                     guides: guides.map { .init(vertical: $0.axis == .vertical, at: $0.position, from: $0.from, to: $0.to) },
                     space: y.map { .init(y: $0, line: spaceLine != nil, moves: spaceLine == nil ? [] : document.movedBySpace(at: $0)) },
                     picker: picker, look: .init(dark: dark), menu: menu, zoom: zoom, capture: onCapture ? true : nil)
    }

    private func shown(_ item: Easel.Item, dark: Bool) -> Drawn {
        var out = DesktopEasels.drawn(item, palette: document.palette, dark: dark)
        // EaselSheetView.textColor(of:): white, on its black band.
        if onCapture, case .text = item.kind { out.colour = "rgb(255 255 255)" }
        return out
    }

    /// placeColorPicker: over the picks when each takes a colour, not while one is drawn.
    private var picker: State.Picker? {
        let items = document.items.filter { picked.contains($0.id) }
        guard tool == .pointer, !items.isEmpty, !(onCapture && items.allSatisfy { if case .text = $0.kind { true } else { false } }), Easel.pickerApplies(to: items.map(\.kind)), let box = Easel.bounds(of: items.map(\.frame)) else { return nil }
        let shades = Set(items.map { $0.shade ?? ($0.color == nil ? Easel.defaultShade($0.kind) : nil) }), now = shades.count == 1 ? shades.first ?? nil : nil
        // The panel is black on either look: its dots are the light ones'.
        let outlines = offersFill ? Set(items.map { $0.outlined == true }) : []
        return .init(box: box, rows: Easel.pickerRows.map { $0.map { .init(shade: $0.rawValue, colour: DesktopEasels.colour($0, document.palette, dark: false), name: DesktopEasels.name($0), on: $0 == now ? true : nil) } }, fills: offersFill ? true : nil, outlined: outlines.count == 1 ? outlines.first : nil)
    }
}

/// Easels on Windows and Linux: their colours, their measures for the interface (`desktop/ui/src/easels.json`), and
/// Library ▸ Easels' tiles.
public enum DesktopEasels {
    public struct Look: Encodable, Equatable, Sendable {
        public var canvas, peek, ink, bar, glyph, picked, hover, line, pill, pillText, pillStep: String
        public init(dark: Bool) {
            let t = EaselTones(dark: dark)
            (canvas, peek, ink) = (css(t.canvas), css(t.peekCanvas), css(t.ink))
            (bar, glyph, picked, hover, line) = (css(t.toolBar), css(t.toolGlyph), css(t.toolPicked), css(t.toolHover), css(t.toolLine))
            (pill, pillText, pillStep) = (css(t.pillFill), css(t.pillText), css(t.pillStep))
        }
    }

    static func css(_ i: EaselTones.Ink) -> String {
        let c = [i.r, i.g, i.b].map { String(Int(($0 * 255).rounded())) }.joined(separator: " ")
        return i.alpha < 1 ? "rgb(\(c) / \(DesktopBoosts.short(i.alpha)))" : "rgb(\(c))"
    }

    /// Arc keeps two of its shades in Display P3.
    static func colour(_ shade: Easel.Shade, _ palette: Easel.Palette?, dark: Bool) -> String {
        let hex = Easel.hex(shade, palette: palette, dark: dark)
        guard Easel.isDisplayP3(shade), let c = HexColor.components(hex) else { return hex }
        return "color(display-p3 \([c.r, c.g, c.b].map { DesktopBoosts.short((Double($0) * 10_000).rounded() / 10_000) }.joined(separator: " ")))"
    }

    /// EaselSheetView.shadeName.
    static func name(_ shade: Easel.Shade) -> String {
        switch shade {
        case .black: L10n.tr("Black")
        case .gray: L10n.tr("Gray")
        case .white: L10n.tr("White")
        case .pink: L10n.tr("Pink")
        case .red: L10n.tr("Red")
        case .yellow: L10n.tr("Yellow")
        case .lightGreen: L10n.tr("Light Green")
        case .darkGreen: L10n.tr("Dark Green")
        case .lightBlue: L10n.tr("Light Blue")
        case .darkBlue: L10n.tr("Dark Blue")
        case .purple: L10n.tr("Purple")
        }
    }

    /// EaselSheetView.draw's arrow: the line, then two flares at its tip, 45° off it.
    static func arrow(_ a: Easel.Point, _ b: Easel.Point) -> [Double] {
        let dx = a.x - b.x, dy = a.y - b.y, length = max((dx * dx + dy * dy).squareRoot(), 1), k = min(32, 0.3 * length) / length, c = 0.5.squareRoot()
        return [a.x, a.y, b.x, b.y, b.x + (dx - dy) * k * c, b.y + (dx + dy) * k * c, b.x + (dx + dy) * k * c, b.y + (dy - dx) * k * c]
    }

    static func drawn(_ item: Easel.Item, palette: Easel.Palette?, dark: Bool) -> DesktopEaselEditor.Drawn {
        let shade = item.shade ?? (item.color == nil ? Easel.defaultShade(item.kind) : nil)
        // Only what reads as a colour goes into the page.
        let own = item.color.flatMap { HexColor.components($0) }.map { DesktopPalette.css(RGB($0.r, $0.g, $0.b)) }
        var out = DesktopEaselEditor.Drawn(id: item.id, kind: "", frame: item.frame, colour: shade.map { colour($0, palette, dark: dark) } ?? own ?? css(EaselTones(dark: dark).ink))
        func file(_ name: String?) -> String? { name.flatMap { Easel.isPlainFileName($0) ? $0 : nil } }
        switch item.kind {
        case .text(let text, let size): (out.kind, out.text, out.size, out.style, out.fixed) = ("text", text, size, item.style, item.fixedWidth)
        case .ellipse: (out.kind, out.outlined) = ("ellipse", item.outlined)
        case .rectangle: (out.kind, out.outlined) = ("rectangle", item.outlined)
        case .arrow(let a, let b): (out.kind, out.points) = ("arrow", arrow(a, b))
        case .freehand(let points): (out.kind, out.points) = ("freehand", points.flatMap { [$0.x, $0.y] })
        case .image(let f): (out.kind, out.file, out.alt) = ("image", file(f), item.altText)
        case .link(let l):
            (out.kind, out.url, out.title, out.file, out.icon) = ("link", l.url, l.title ?? l.host, file(l.image), file(l.icon))
            if Easel.isVideo(l.url), item.frame.height - min(Easel.linkBarHeight, item.frame.height) > 60 { out.video = true }
        case .capture(let c):
            (out.kind, out.url, out.title, out.file, out.live) = ("capture", c.url, c.title ?? Easel.Link(url: c.url).host, file(c.image), c.live)
            if Easel.showsCaptureBar(card: item.frame) {
                out.buttons = Easel.captureBarButtonRects(c, card: item.frame).map { button, at in
                    .init(name: button.rawValue, title: button == .open ? L10n.tr("Open") : button == .showLive ? L10n.tr("Show Live Website") : L10n.tr("Show Screenshot"), at: at)
                }
            }
        }
        return out
    }

    // MARK: Library ▸ Easels

    /// A tile (EaselTile): the easel drawn small, or the picture or capture it is set to show.
    public struct Tile: Encodable, Equatable, Sendable {
        public var id: UUID
        public var title: String
        /// What is drawn, and the box it is fitted to.
        public var items: [DesktopEaselEditor.Drawn]
        public var box: Easel.Rect?
        /// One picture alone.
        public var picture: String?
    }

    /// The latest edited first; the light colours whatever the look, on a white card.
    public static func tiles(_ easels: [Easel], query: String) -> [Tile] {
        let needle = query.lowercased().trimmingCharacters(in: .whitespaces)
        return easels.filter { needle.isEmpty || $0.title.lowercased().contains(needle) }.map { easel in
            var picture: String?
            switch easel.thumbnailItem?.kind {
            case .image(let f)?: picture = f
            case .capture(let c)?: picture = c.image
            default: break
            }
            picture = picture.flatMap { Easel.isPlainFileName($0) ? $0 : nil }
            return .init(id: easel.id, title: easel.isUntitled ? L10n.tr("Untitled Easel") : easel.title, items: picture == nil ? easel.items.map { drawn($0, palette: easel.palette, dark: false) } : [],
                         box: picture == nil ? Easel.bounds(of: easel.items.map(\.frame)) : nil, picture: picture)
        }
    }

    public static func empty(any: Bool) -> (title: String, detail: String?) {
        any ? (L10n.tr("No matches"), nil) : (L10n.tr("Out of ideas!"), L10n.tr("Choose File ▸ New Easel to create a new Easel."))
    }

    // MARK: Sharing

    public static func isLink(_ url: String) -> Bool { EaselShareLink.isInstallLink(url) }

    /// EaselShare.offer's question; `received`: what a yes adds.
    public static func offer(_ link: String) -> (dialog: DesktopDialog, received: EaselShareLink.Received?) {
        guard let received = EaselShareLink.easel(from: link) else {
            return (.init(title: L10n.tr("This Easel Link Doesn’t Work"), message: L10n.tr("It may have been cut short when it was copied.")), nil)
        }
        let title = received.easel.title
        return (.init(title: L10n.tr("Add the “\(title)” Easel?"),
                      message: L10n.plural("It opens as a new Easel in this space, with %lld items. Changes you make stay on this computer.",
                                           one: "It opens as a new Easel in this space, with %lld item. Changes you make stay on this computer.", received.easel.items.count),
                      actions: [DialogAction(L10n.tr("Add Easel")), .cancel]), received)
    }

    /// EaselShare.add: without the items whose picture `written` doesn't have; a link card only loses it.
    public static func adding(_ easel: Easel, written: Set<String>) -> Easel {
        var easel = easel
        easel.items = easel.items.compactMap { item in
            var item = item
            switch item.kind {
            case .image(let f): return written.contains(f) ? item : nil
            case .capture(let c): return written.contains(c.image) ? item : nil
            case .link(var l):
                l.image = l.image.flatMap { written.contains($0) ? $0 : nil }
                l.icon = l.icon.flatMap { written.contains($0) ? $0 : nil }
                item.kind = .link(l)
                return item
            default: return item
            }
        }
        return easel
    }

    /// Every picture a link may carry, at each size `EaselShareLink` tries, the largest first.
    public static func requests(_ easel: Easel) -> [EaselShareLink.PictureRequest] {
        var found: [EaselShareLink.PictureRequest] = []
        func add(_ file: String?, icon: Bool = false) {
            guard let file, Easel.isPlainFileName(file) else { return }
            for side in icon ? [EaselShareLink.iconSide] : EaselShareLink.pictureSteps {
                let request = EaselShareLink.PictureRequest(file: file, side: side, isIcon: icon)
                if !found.contains(request) { found.append(request) }
            }
        }
        for item in easel.items {
            switch item.kind {
            case .image(let f): add(f)
            case .capture(let c): add(c.image)
            case .link(let l):
                add(l.image)
                add(l.icon, icon: true)
            default: break
            }
        }
        return found
    }

    // MARK: The interface's measures

    /// EaselCanvasView.swift's and EaselCards.swift's; the test compares them.
    struct Measures: Encodable {
        struct Button: Encodable { var tool: String; var x: Double; var symbol: String; var name: String; var key: String? }
        /// What the interface works out as it scrolls, against `Easel`'s own answers.
        struct Extent: Encodable { var width: Double; var items: [Easel.Rect]; var visible: Easel.Rect; var keeping: Easel.Rect?; var gives: Easel.Rect }
        var canvasHeight = Easel.canvasHeight, titleWidth = Easel.titleWidth, titleTop = Easel.titleTop + 24, titleHeight = 48.0
        var zoomLeast = Easel.zoomRange.lowerBound, zoomMost = Easel.zoomRange.upperBound, reach = Easel.canvasReach
        var textMin = Easel.textMinWidth, textMax = Easel.textMaxWidth, textPadding = Easel.textPadding, textPlaceholder = L10n.key("Start typing to enter text")
        var fillOpacity = Easel.shapeFillOpacity, stroke = Easel.shapeStroke
        var barHeight = Double(EaselToolbarLayout.height), barWidth = Double(EaselToolbarLayout.width), barInset = 16.0, button = Double(EaselToolbarLayout.button), divider = Double(EaselToolbarLayout.divider.minX)
        var buttons: [Button] = EaselToolbarLayout.items.map { item in
            let x = Double(EaselToolbarLayout.rect(of: item).minX)
            guard case .tool(let tool) = item else { return .init(tool: "duplicate", x: x, symbol: "square.on.square", name: L10n.key("Duplicate")) }
            let (symbol, name) = switch tool {
            case .pointer: ("cursorarrow", L10n.key("Select"))
            case .image: ("photo", L10n.key("Image"))
            case .text: ("character", L10n.key("Text"))
            case .ellipse: ("circle", L10n.key("Ellipse"))
            case .rectangle: ("square", L10n.key("Rectangle"))
            case .arrow: ("arrow.up.right", L10n.key("Arrow"))
            case .freehand: ("scribble", L10n.key("Draw"))
            }
            return .init(tool: tool.rawValue, x: x, symbol: symbol, name: name, key: tool.keyHint)
        }
        var pillWidth = Easel.SizePill.width, pillHeight = Easel.SizePill.height, pillPoint = Easel.SizePill.pointDepth, pillGap = Easel.SizePill.gap, pillRow = Easel.SizePill.rowHeight, pillInset = Easel.SizePill.inset
        var pickerWidth = 180.0, pickerHeight = 69.0, pickerArrow = 6.0, pickerGap = 7.0, dot = 20.0, pitch = 26.0, dotRows = [21.0, 47.0]
        /// The picker stays this far in from the canvas' edges, and its arrow this far from its own ends (#2710).
        var pickerEdge = Easel.ColorPicker.edgeInset, pickerMargin = Easel.ColorPicker.cornerRadius + Easel.ColorPicker.arrowHalfWidth
        struct Picker: Encodable { var target: Easel.Rect; var bounds: Easel.Rect?; var fills: Bool; var avoiding: Easel.Rect?; var gives: Easel.Rect; var side: String; var arrow: Double }
        var pickers: [Picker] = {
            func r(_ x: Double, _ y: Double, _ w: Double, _ h: Double) -> Easel.Rect { .init(x: x, y: y, width: w, height: h) }
            let sheet = r(0, 0, 900, 600), bar = r(12, 544, 272, 44)
            let cases: [(Easel.Rect, Easel.Rect?, Bool, Easel.Rect?)] = [
                (r(100, 200, 80, 60), nil, false, nil), (r(400, 200, 80, 60), sheet, true, bar), (r(400, 10, 80, 60), sheet, true, bar), (r(2, 300, 20, 20), sheet, true, bar),
                (r(890, 40, 8, 8), sheet, false, bar), (r(20, 5, 300, 590), sheet, true, bar), (r(500, 5, 300, 590), sheet, true, bar), (r(30, 30, 100, 440), sheet, true, bar),
                (r(20, 20, 60, 60), r(0, 0, 150, 60), true, nil), (r(20, 10, 60, 90), r(0, 0, 320, 120), true, r(12, 64, 272, 44)), (r(20, 10, 60, 90), r(0, 0, 640, 120), true, r(12, 64, 272, 44)),
                (r(10, 90, 60, 40), r(0, 0, 640, 170), true, r(12, 100, 272, 44)), (r(-280, -40, 20, 20), r(-300, -50, 1650, 3050), false, nil),
            ]
            return cases.map { target, bounds, fills, avoiding in
                let at = Easel.ColorPicker.placement(for: target, in: bounds, offersFill: fills, avoiding: avoiding)
                return .init(target: target, bounds: bounds, fills: fills, avoiding: avoiding, gives: at.frame, side: "\(at.side)", arrow: at.arrowX)
            }
        }()
        /// Filled and Outline, right of the dots on a capture (#2154), and their line and the ring of the one in use.
        var fillWidth = 44.0, fillAt = 9.0, pickerTone = css(EaselTones(dark: true).toolPicked), hoverEdge = Easel.shapeHoverEdge
        var linkBar = Easel.linkBarHeight, captureBar = Easel.captureBarHeight, captureInset = Easel.captureBarInset
        var spaceReach = Easel.SpaceHandle.reach, spaceSize = Easel.SpaceHandle.size, spaceInset = Easel.SpaceHandle.inset, spaceRing = Easel.SpaceHandle.ring, spaceCorner = Easel.SpaceHandle.corner
        var grab = Easel.cornerGrab
        var tileScale = Double(EaselTileHover.scale), tileSeconds = EaselTileHover.duration, tileRest = Double(EaselTileHover.restFill), tileHover = Double(EaselTileHover.hoverFill)
        var zooms = [-20.0, -1, 0, 0.5, 3, 20].map { [$0, Easel.magnification(zoomLevel: $0)] }
        struct Pinch: Encodable { var to, from, home: Easel.Rect; var pointer: Double; var gives: Double }
        var pinches: [Pinch] = {
            func r(_ x: Double, _ w: Double) -> Easel.Rect { .init(x: x, y: 40, width: w, height: 600) }
            let cases: [(Easel.Rect, Easel.Rect, Double)] = [(r(120, 1000), r(0, 900), 300), (r(200, 700), r(0, 900), 450), (r(-50, 700), r(0, 900), 10), (r(1100, 700), r(1000, 900), 1500), (r(700, 950), r(600, 900), 800)]
            return cases.map { .init(to: $0, from: $1, home: Easel.home(width: 900), pointer: $2, gives: Easel.pinched(to: $0, from: $1, home: Easel.home(width: 900), pointer: $2).x) }
        }()
        var extents: [Extent] = {
            func r(_ x: Double, _ y: Double, _ w: Double, _ h: Double) -> Easel.Rect { .init(x: x, y: y, width: w, height: h) }
            let cases: [(Double, [Easel.Rect], Easel.Rect, Easel.Rect?)] = [
                (900, [], r(0, 0, 900, 600), nil), (900, [r(1200, 3000, 200, 80.5)], r(0, 0, 900, 600), nil), (900, [r(-300, -50, 20, 20)], r(100, 2400, 450, 300), nil),
                (900, [r(2_000_000, 0, 10, 10)], r(0, 0, 1800, 1200), nil), (900, [], r(0, 0, 900, 600), r(-100, 0, 3000, 9000)),
            ]
            return cases.map { w, items, visible, keeping in
                .init(width: w, items: items, visible: visible, keeping: keeping, gives: Easel.extent(home: Easel.home(width: w), items: items, visible: visible, keeping: keeping))
            }
        }()
    }
    public static var json: String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .prettyPrinted, .withoutEscapingSlashes]
        return String(decoding: (try? encoder.encode(Measures())) ?? Data(), as: UTF8.self) + "\n"
    }
}

extension DesktopDialog {
    /// AppDialog.easelDeletion and easelLive, and EaselSheetView.editAltText's alert.
    public static var deleteEasel: DesktopDialog {
        .init(title: L10n.tr("Are you sure you want to delete this Easel?"), message: L10n.tr("Doing so will delete the Easel permanently."), actions: [DialogAction(L10n.tr("Delete"), role: .destructive), .cancel])
    }
    public static var easelLive: DesktopDialog {
        .init(title: L10n.tr("Replace this screenshot with the live website?"),
              message: L10n.tr("See an up-to-date, interactive view of whatever you've captured. This does not work on all sites. You can always flip back to the screenshot from this menu."),
              actions: [DialogAction(L10n.tr("Show Live Website")), .cancel])
    }
    public static var easelNotAdded: DesktopDialog {
        .init(title: L10n.tr("Cra Couldn’t Add This Easel"), message: L10n.tr("The Easel couldn’t be read or saved on this computer."))
    }
    public static func altText(_ text: String) -> DesktopDialog {
        .init(title: L10n.tr("Alt Text"), message: L10n.tr("Describe this image for people who can't see it."), actions: [DialogAction(L10n.tr("Save")), .cancel], icon: .none, input: text, buttonSpacing: 21.5)
    }
}
