@testable import CraCore
import Foundation
import Testing

/// #expect takes no mutating call.
@dynamicMemberLookup private final class Board {
    var it: DesktopEaselEditor
    init(_ items: [Easel.Item] = [], onCapture: Bool = false) {
        it = .init(Easel(title: "Plans", items: items), onCapture: onCapture)
        _ = run("view", width: 1000)
    }
    subscript<T>(dynamicMember path: KeyPath<DesktopEaselEditor, T>) -> T { it[keyPath: path] }
    @discardableResult func run(_ act: String, _ x: Double? = nil, _ y: Double? = nil, text: String? = nil, item: UUID? = nil, clicks: Int? = nil, extend: Bool? = nil, free: Bool? = nil,
                                keep: Bool? = nil, longest: Double? = nil, height: Double? = nil, points: [Double]? = nil, n: Int? = nil, width: Double? = nil, at: [Double]? = nil) -> [DesktopEaselEditor.Effect]? {
        var e = DesktopEaselEditor.Event(act, x: x, y: y)
        (e.text, e.item, e.clicks, e.extend, e.free, e.keep, e.longest, e.height, e.points, e.n, e.width, e.at) = (text, item, clicks, extend, free, keep, longest, height, points, n, width, at)
        (e.edge, e.scale) = (0, 1)
        return it.run(e)
    }
    func drag(_ a: (Double, Double), _ b: (Double, Double), extend: Bool? = nil, free: Bool? = true, keep: Bool? = nil) {
        run("press", a.0, a.1, extend: extend)
        run("drag", b.0, b.1, free: free, keep: keep)
        run("release", b.0, b.1)
    }
    var frames: [Easel.Rect] { it.document.items.map(\.frame) }
}

@Suite struct DesktopEaselsTests {
    private static let root = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    private static func mac(_ file: String) throws -> String { try String(contentsOf: root.appending(path: "Sources/Cra/\(file)"), encoding: .utf8) }
    private static func box(_ x: Double, _ y: Double, _ w: Double = 100, _ h: Double = 100) -> Easel.Item { .init(kind: .rectangle, frame: .init(x: x, y: y, width: w, height: h)) }
    private static let area = Easel.Rect(x: 0, y: 0, width: 800, height: 400)
    private static func capture(_ live: Bool? = nil) -> Easel.Item {
        var c = Easel.Capture(url: "https://a.example/?utm_source=x", title: "A", image: "a.png")
        (c.viewport, c.scroll, c.area, c.live) = (.init(1200, 800), .init(0, 0), area, live)
        return .init(kind: .capture(c), frame: .init(x: 100, y: 100, width: 400, height: 200))
    }

    @Test func aToolDrawsThenGivesThePointerBack() {
        let b = Board()
        b.run("tool", text: "rectangle")
        b.run("press", 100, 100)
        b.run("drag", 160, 180)
        #expect(b.it.state(dark: false).preview?.frame == .init(x: 100, y: 100, width: 60, height: 80) && b.document.items.isEmpty && b.changes == 0)
        b.run("release", 160, 180)
        #expect(b.frames == [.init(x: 100, y: 100, width: 60, height: 80)] && b.tool == .pointer && b.picked == b.document.items.map(\.id) && b.changes == 1)
        #expect(b.it.state(dark: false).preview == nil)
        // A click places Arc's own size.
        b.run("tool", text: "ellipse")
        b.drag((500, 500), (500, 500))
        #expect(b.frames[1].width == Easel.placedShapeSide)
        #expect(b.run("undo") != nil && b.document.items.count == 1 && b.run("undo") != nil && b.document.items.isEmpty && b.run("undo") == nil)
        #expect(b.run("redo") != nil && b.document.items.count == 1)
    }

    /// EaselSheetView.editsImage (#2154): no title and no space handle, and texts in white on their band.
    @Test func aCapturesEditorIsAnEaselWithItsOwnText() throws {
        let b = Board(onCapture: true)
        b.run("hover", 3, 200)
        #expect(b.it.state(dark: false).space == nil && b.it.state(dark: false).capture == true && Board().it.state(dark: false).capture == nil)
        b.run("key", text: "t")
        b.run("press", 50, 100, longest: 250.2, height: 28)
        let text = try #require(b.document.items.first)
        #expect(text.frame == .init(x: 50, y: 86, width: Easel.CaptureText.boxWidth(placeholder: 250.2), height: 28) && text.fixedWidth == true && b.typing == text.id && b.tool == .pointer)
        #expect(b.it.state(dark: false).items[0].colour == "rgb(255 255 255)" && b.it.state(dark: false).picker == nil)
        b.run("type", text: "Here", item: text.id, longest: 60, height: 56.2)
        #expect(b.frames[0].width == text.frame.width && b.frames[0].height == 57)
        b.run("tool", text: "rectangle")
        b.drag((200, 200), (300, 300))
        #expect(b.it.state(dark: true).picker != nil)
        // An empty box goes as the editor closes, and nothing stays picked.
        b.run("tool", text: "text")
        b.run("press", 10, 300, longest: 250, height: 28)
        #expect(b.document.items.count == 3)
        b.it.finishCapture()
        #expect(b.document.items.count == 2 && b.picked.isEmpty && b.typing == nil)
        #expect(b.run("undo") != nil)
    }

    /// There is no live page over a capture: a card pasted there is its picture.
    @Test func aShapeOnACaptureCanBeAnOutline() throws {
        let b = Board([Self.box(100, 100), Easel.newText(at: .init(300, 300))], onCapture: true)
        var picker: DesktopEaselEditor.State.Picker? { b.it.state(dark: false).picker }
        b.run("press", 150, 150); b.run("release", 150, 150)
        #expect(picker?.fills == true && picker?.outlined == false && b.run("outline", free: false) == nil, "it is filled")
        b.run("outline", free: true)
        #expect(b.document.items[0].outlined == true && picker?.outlined == true && b.it.state(dark: false).items[0].outlined == true)
        b.run("tool", text: "ellipse")
        b.drag((500, 500), (600, 600))
        #expect(b.document.items.last?.outlined == true, "the next one too")
        b.run("press", 150, 150, extend: true); b.run("release", 150, 150)
        b.run("outline", free: false)
        #expect(b.document.items.filter { $0.outlined == true }.isEmpty && b.run("undo") != nil && b.document.items.last?.outlined == true, "one step back")
        b.run("press", 310, 310, extend: true); b.run("release", 310, 310)
        #expect(picker?.fills == nil && b.run("outline", free: true) == nil, "not with a text")
        let easel = Board([Self.box(100, 100)])
        easel.run("press", 150, 150); easel.run("release", 150, 150)
        #expect(easel.it.state(dark: false).picker?.fills == nil && easel.run("outline", free: true) == nil, "an easel keeps Arc's picker")
    }

    @Test func aCardPastedOnACaptureStaysAPicture() throws {
        let b = Board(onCapture: true)
        _ = b.it.paste([Self.capture(true)], from: UUID())
        guard case .capture(let c)? = b.document.items.first?.kind else { Issue.record("no card"); return }
        #expect(c.live == nil && !c.canGoLive && c.url.hasPrefix("https://a.example/"))
    }

    @Test func thePencilStaysAndPicksNothing() {
        let b = Board()
        b.run("key", text: "p")
        #expect(b.tool == .freehand && b.run("stroke", points: [1, 2]) == nil && b.run("stroke", points: [1, 2, 3, .infinity]) == nil)
        b.run("stroke", points: [100, 200, 110, 190, 130, 220])
        #expect(b.tool == .freehand && b.picked.isEmpty && b.frames == [.init(x: 100, y: 190, width: 30, height: 30)])
        b.run("key", text: "Escape")
        #expect(b.tool == .pointer && b.run("stroke", points: [1, 2, 3, 4]) == nil && b.run("key", text: "Escape") == nil)
    }

    @Test func aDragMovesOnceAndSnapsWithoutCtrl() {
        let b = Board([Self.box(100, 100), Self.box(400, 300)])
        b.run("press", 150, 150)
        b.run("drag", 160, 352)
        #expect(b.frames[0].y == 300 && !b.it.state(dark: false).guides.isEmpty && b.changes == 0)
        b.run("drag", 160, 352, free: true)
        #expect(b.frames[0].y == 302)
        b.run("release", 160, 352)
        #expect(b.changes == 1 && b.it.state(dark: false).guides.isEmpty)
        b.run("undo")
        #expect(b.frames[0].y == 100)
        // It stops at the page's top and left.
        b.drag((150, 150), (-400, -400))
        #expect(b.frames[0].x == 0 && b.frames[0].y == 0)
        // Taken from under the hand: as it was.
        b.run("press", 450, 350)
        b.run("drag", 600, 600)
        b.run("cancel")
        #expect(b.frames[1].x == 400)
    }

    @Test func aCornerResizesAndShiftKeepsTheProportions() {
        let b = Board([Self.box(100, 100, 200, 100)])
        b.run("press", 150, 150)
        b.run("release", 150, 150)
        #expect(b.it.state(dark: false).resizes)
        b.drag((300, 200), (400, 400))
        #expect(b.frames[0] == .init(x: 100, y: 100, width: 300, height: 300))
        b.drag((400, 400), (500, 420), keep: true)
        #expect(b.frames[0].width == b.frames[0].height)
    }

    @Test func aBoxAndCtrlPickSeveral() {
        let b = Board([Self.box(100, 100), Self.box(300, 100), Self.box(600, 600)])
        b.run("press", 50, 50)
        b.run("drag", 350, 150)
        #expect(b.picked.count == 2 && b.it.state(dark: false).band != nil)
        b.run("release", 350, 150)
        #expect(b.it.state(dark: false).band == nil)
        b.run("press", 650, 650, extend: true)
        b.run("release", 650, 650)
        #expect(b.picked.count == 3 && !b.it.state(dark: false).resizes)
        // A press on one of them keeps them, to drag; let go in place, it alone stays.
        b.drag((120, 120), (130, 120))
        #expect(b.picked.count == 3 && b.frames.map(\.x) == [110, 310, 610])
        b.run("press", 650, 650)
        b.run("release", 650, 650)
        #expect(b.picked == [b.document.items[2].id])
        b.run("all")
        b.run("key", text: "Delete")
        #expect(b.document.items.isEmpty && b.run("key", text: "Delete") == nil)
    }

    @Test func theSpaceHandleMovesWhatIsBelow() {
        let b = Board([Self.box(100, 100), Self.box(100, 400)])
        b.run("hover", 10, 300)
        #expect(b.it.state(dark: false).space == .init(y: 300, line: true, moves: [b.document.items[1].id]))
        b.run("press", 10, 300)
        b.run("drag", 10, 350)
        #expect(b.it.state(dark: false).space?.line == false)
        b.run("release", 10, 350)
        #expect(b.frames.map(\.y) == [100, 450] && b.changes == 1 && b.it.state(dark: false).space == nil)
        b.run("hover", 300, 300)
        #expect(b.it.state(dark: false).space == nil)
    }

    @Test func textIsTypedInOneStepAndFitsWhatTheInterfaceMeasured() throws {
        let b = Board()
        b.run("press", 200, 300, clicks: 2)
        let id = try #require(b.typing)
        #expect(b.picked == [id] && b.frames[0].width == Easel.textMinWidth)
        b.run("focus", item: id)
        b.run("type", text: "a", item: id, longest: 9, height: 26)
        b.run("type", text: "a long line", item: id, longest: 400.4, height: 26)
        #expect(b.frames[0].width == 409 && b.frames[0].height == 27)
        b.run("type", text: "a longer one", item: id, longest: 900, height: 52)
        #expect(b.frames[0].width == Easel.textMaxWidth && b.frames[0].height == 52)
        b.run("finish", item: id)
        #expect(b.typing == nil && b.picked == [id])
        b.run("undo")
        #expect(b.it.state(dark: false).items[0].text == "")
        b.run("undo")
        #expect(b.document.items.isEmpty)
        #expect(b.run("type", text: "x", item: id, longest: 1, height: 1) == nil)
    }

    /// The box left says it is done after the next one has the keyboard: that one goes on.
    @Test func aTextLeftDoesNotEndTheNextOne() throws {
        let b = Board()
        b.run("press", 200, 300, clicks: 2)
        let first = try #require(b.typing)
        b.run("type", text: "one", item: first, longest: 9, height: 26)
        b.run("press", 200, 600, clicks: 2)
        let second = try #require(b.typing)
        #expect(second != first)
        b.run("finish", item: first)
        #expect(b.typing == second)
        b.run("finish", item: second)
        #expect(b.typing == nil)
    }

    /// Opening one from a Mac writes nothing: only the person's changes do.
    @Test func measuringATextIsNoChange() throws {
        let b = Board([Easel.newText(at: .init(200, 200))]), id = b.document.items[0].id
        b.run("fit", item: id, longest: 300, height: 26)
        #expect(b.frames[0].width == 308 && b.changes == 0 && !b.history.canUndo)
        #expect(b.run("fit", item: id, longest: -1, height: 26) == nil && b.run("fit", item: UUID(), longest: 1, height: 26) == nil)
        // A width set by hand stays, and the text wraps in it.
        b.drag((250, 200), (250, 200))
        b.drag((508, 200), (408, 200))
        b.run("fit", item: id, longest: 300, height: 52)
        #expect(b.frames[0].width == 208 && b.frames[0].height == 52 && b.document.items[0].fixedWidth == true)
    }

    @Test func theTitleIsNamedAndTheLetterPillActsOnIt() {
        let b = Board()
        b.run("focus")
        #expect(b.titlePicked)
        b.run("title", text: "Trip")
        b.run("title", text: "")
        #expect(b.document.title == L10n.tr("Untitled Easel") && b.it.state(dark: false).title == "")
        b.run("size", n: 4)
        b.run("style")
        #expect(b.document.titleSize == 38 && b.document.titleStyle == .serif)
        for _ in 0..<40 { b.run("size", n: 4) }
        #expect(b.document.titleSize == 96)
        b.run("press", 500, 900)
        #expect(!b.titlePicked && b.run("style") == nil && b.run("size", n: 4) == nil)
    }

    @Test func aTextTakesItsSizeStyleAndColour() {
        let b = Board([Easel.newText(at: .init(200, 200))])
        b.run("all")
        #expect(b.it.state(dark: false).picker != nil)
        b.run("size", n: -4)
        b.run("style")
        b.run("shade", text: "red")
        guard case .text(_, let size) = b.document.items[0].kind else { Issue.record("no text"); return }
        #expect(size == 14 && b.document.items[0].style == .serif && b.document.items[0].shade == .red && b.run("shade", text: "mauve") == nil)
        #expect(b.it.state(dark: false).picker?.rows.flatMap { $0 }.filter { $0.on == true }.map(\.shade) == ["red"])
    }

    @Test func cardsOpenTheirPages() {
        let link = Easel.Item(kind: .link(.init(url: "https://b.example/")), frame: .init(x: 100, y: 500, width: 459, height: 324))
        let b = Board([Self.capture(), link]), id = b.document.items[0].id
        #expect(b.run("press", 300, 200, clicks: 2) == [.open("https://a.example/?utm_source=x")])
        #expect(b.run("press", 300, 600, clicks: 2) == [.open("https://b.example/")])
        #expect(b.run("press", 100 + 459 - 30, 500 + 324 - 30) == [.open("https://b.example/")])
        let buttons = b.it.state(dark: true).items[0].buttons ?? []
        #expect(buttons.map(\.name) == ["showLive", "open"])
        #expect(b.run("press", buttons[0].at.x + 5, buttons[0].at.y + 5) == [.askLive(id)])
        b.it.setLive(true, id)
        #expect(b.it.state(dark: true).items[0].buttons?.map(\.name) == ["showScreenshot", "open"] && b.it.state(dark: true).items[0].live == true)
        // Picked first, then a click reaches its page, in the page's own points.
        #expect(b.run("press", 200, 150) == [])
        b.run("release", 200, 150)
        #expect(b.run("press", 200, 150) == [.clickLive(id, .init(200, 100))])
        b.run("press", buttons[0].at.x + 5, buttons[0].at.y + 5)
        #expect(b.it.state(dark: true).items[0].live == nil)
    }

    @Test func whatIsAddedGoesInTheMiddleOfTheView() {
        let b = Board()
        b.it.view = .init(x: 100, y: 1000, width: 800, height: 600)
        b.it.addPicture("p.png", width: 840, height: 420)
        #expect(b.frames[0] == .init(x: 290, y: 1195, width: 420, height: 210))
        b.it.addPicture("../p.png", width: 10, height: 10)
        #expect(b.document.items.count == 1)
        let id = b.it.addLink("https://a.example/", at: .init(500, 500)), steps = b.history.undos.count
        b.it.fill(id, with: .init(title: "A page"), image: "i.png", icon: nil)
        #expect(b.history.undos.count == steps && b.it.state(dark: false).items[1].title == "A page" && b.it.state(dark: false).items[1].file == "i.png")
        #expect(b.run("link", text: "not a page") == nil && b.run("link", 1, 1, text: "https://c.example") != nil)
    }

    @Test func copiesKeepTheirPlacesAndPicturesGetNewNames() throws {
        let b = Board([Easel.Item(kind: .image(file: "a.png"), frame: .init(x: 100, y: 100, width: 50, height: 50)), Self.box(200, 100)])
        b.run("all")
        guard case .copyPictures(let copies)? = b.run("duplicate")?.first else { Issue.record("no copy"); return }
        #expect(copies.map(\.from) == ["a.png"] && copies[0].to.hasSuffix(".png") && b.frames[2].x == 120 && b.picked == b.document.items.suffix(2).map(\.id))
        b.run("all")
        #expect(b.run("copy") == [.copy(cutting: false)] && b.copied.items.count == 4 && b.copied.text == nil)
        // Where it was, beside; on another easel, in its view.
        #expect(b.it.paste(Array(b.document.items.prefix(1)), from: b.document.id).isEmpty && b.frames[4].x == 120)
        let other = Board()
        other.it.view = .init(x: 0, y: 5000, width: 1000, height: 600)
        #expect(other.it.paste(Array(b.document.items.prefix(2)), from: b.document.id).count == 1)
        #expect(other.frames[1].x - other.frames[0].x == 100 && other.frames[0].y == 5250)
        let bad = Easel.Item(kind: .image(file: "../../settings.json"), frame: .init(x: 0, y: 0, width: 5, height: 5))
        #expect(other.it.paste([bad], from: UUID()).isEmpty && other.document.items.count == 2)
        let text = Board([Easel.Item(kind: .text("words", size: 18), frame: .init(x: 100, y: 100, width: 50, height: 50))])
        text.run("all")
        #expect(text.copied.text == "words")
    }

    @Test func theMenusAreTheMacs() throws {
        let b = Board([Self.box(100, 100), Easel.Item(kind: .image(file: "a.png"), frame: .init(x: 600, y: 100, width: 50, height: 50)), Self.capture()])
        b.run("menu", 900, 900, at: [5, 6])
        #expect(b.menu?.n == 1 && b.menu?.x == 5 && b.menu?.groups.map { $0.map(\.title) } == [["Paste"], ["Color Palette"], ["Use Alignment Guides"]])
        b.run("choose", text: "palette:chill")
        #expect(b.document.palette == .chill && b.run("choose", text: "palette:none") == nil && b.run("choose", text: "guides") == [.toggleGuides] && b.run("choose", text: "delete") == nil)
        b.run("menu", 610, 110, at: [0, 0])
        #expect(b.menu?.groups.map { $0.map(\.action) } == [["front", "back", "delete"], ["cut", "copy", "paste"], ["duplicate"], ["altText", "thumbnail"]])
        let id = b.document.items[1].id
        #expect(b.run("choose", text: "altText") == [.askAltText(id)])
        b.it.setAltText("  A cat ", id)
        b.run("choose", text: "thumbnail")
        b.run("choose", text: "front")
        #expect(b.document.items.last?.altText == "A cat" && b.document.thumbnail == id)
        b.run("menu", 610, 110, at: [0, 0])
        #expect(b.menu?.groups[0][0].off == true && b.menu?.groups[3].map(\.title) == ["Edit Alt Text…", "Reset to Default Thumbnail"])
        b.run("menu", 150, 250, at: [0, 0])
        #expect(b.menu?.groups[3].map(\.action) == ["live", "captureURL", "thumbnail"] && b.run("choose", text: "captureURL") == [.copyText("https://a.example/")])
        b.run("all")
        b.run("menu", 150, 250, at: [0, 0])
        #expect(b.menu?.groups.count == 3 && b.picked.count == 3)
        // Each title is written in the Mac's canvas.
        let canvas = try Self.mac("UI/Easel/EaselCanvasView.swift")
        for title in ["Bring to Front", "Send to Back", "Cut", "Copy", "Paste", "Duplicate", "Show Live Website", "Show Screenshot", "Copy Capture URL", "Add Alt Text…", "Edit Alt Text…", "Set as Easel Thumbnail",
                      "Reset to Default Thumbnail", "Color Palette", "Use Alignment Guides", DesktopDialog.altText("").title, DesktopDialog.altText("").message] { #expect(canvas.contains("L10n.tr(\"\(title)\")"), "\(title)") }
        let dialogs = try Self.mac("UI/Windows/AppDialog.swift")
        for text in [DesktopDialog.deleteEasel, .easelLive].flatMap({ [$0.title, $0.message] }) { #expect(dialogs.contains(text)) }
    }

    @Test func aChangeFromElsewhereCantBeUndone() {
        let b = Board([Self.box(100, 100)])
        b.drag((150, 150), (250, 150))
        var other = b.document
        other.items = []
        b.it.replace(with: other)
        #expect(b.document.items.isEmpty && b.picked.isEmpty && !b.history.canUndo)
    }

    @Test func itIsDrawnInTheMacsColours() {
        let items = [Easel.Item(kind: .arrow(from: .init(0, 0), to: .init(100, 0)), frame: .init(x: 0, y: 0, width: 100, height: 0)),
                     Easel.Item(kind: .rectangle, frame: .init(x: 0, y: 0, width: 9, height: 9), color: "url(x)")]
        let s = DesktopEaselEditor(Easel(items: items)).state(dark: true)
        #expect(s.items[0].points?.count == 8 && abs((s.items[0].points?[4] ?? 0) - (100 - 30 * 0.5.squareRoot())) < 0.001)
        #expect(s.items[1].colour == "rgb(255 255 255 / 0.92)" && s.look.canvas == "rgb(0 0 0 / 0.5)")
        #expect(DesktopEasels.colour(.lightGreen, nil, dark: false).hasPrefix("color(display-p3 ") && DesktopEasels.colour(.red, nil, dark: false).hasPrefix("#"))
        #expect(DesktopEaselEditor(Easel(items: [.init(kind: .image(file: "../a.png"), frame: .init(x: 0, y: 0, width: 1, height: 1))])).state(dark: true).items[0].file == nil)
    }

    @Test func theLibraryShowsThemSmall() {
        var pictured = Easel(title: "Trip", items: [.init(kind: .image(file: "a.png"), frame: .init(x: 0, y: 0, width: 10, height: 10)), Self.box(50, 0)])
        pictured.thumbnail = pictured.items[0].id
        let tiles = DesktopEasels.tiles([pictured, Easel(title: "", items: [Self.box(10, 20)]), Easel()], query: "")
        #expect(tiles.map(\.title) == ["Trip", "Untitled Easel", "Untitled Easel"] && tiles[0].picture == "a.png" && tiles[0].items.isEmpty)
        #expect(tiles[1].box == .init(x: 10, y: 20, width: 100, height: 100) && tiles[2].box == nil)
        #expect(DesktopEasels.tiles([pictured, Easel()], query: " tri").count == 1)
        #expect(DesktopEasels.empty(any: false).title == "Out of ideas!")
    }

    @Test func aSharedOneIsAskedAboutFirst() throws {
        #expect(DesktopEasels.offer("cra-easel:nonsense").received == nil)
        let easel = Easel(title: "Trip", items: [Self.box(0, 0)]), link = try #require(EaselShareLink.link(for: easel) { _ in nil })
        let offer = DesktopEasels.offer(try #require(EaselShareLink.installLink(for: link.link)))
        #expect(offer.dialog.title == "Add the “Trip” Easel?" && offer.received?.easel.items.count == 1 && offer.dialog.message.contains("with 1 item."))
        let card = Easel.Item(kind: .link(.init(url: "https://a.example", image: "a.png", icon: "b.png")), frame: .init(x: 0, y: 0, width: 9, height: 9))
        let kept = DesktopEasels.adding(Easel(items: [card, Self.capture()]), written: ["b.png"])
        guard case .link(let l)? = kept.items.first?.kind else { Issue.record("no card"); return }
        #expect(kept.items.count == 1 && l.image == nil && l.icon == "b.png")
    }

    /// The interface draws them before the link is made: one it wasn't asked for would be left out.
    @Test func aLinkAsksForNoOtherPicture() {
        let card = Easel.Item(kind: .link(.init(url: "https://a.example", image: "l.png", icon: "i.png")), frame: .init(x: 0, y: 0, width: 9, height: 9))
        let easel = Easel(items: [card, Self.capture(), .init(kind: .image(file: "p.png"), frame: .init(x: 0, y: 0, width: 9, height: 9)), .init(kind: .image(file: "../x.png"), frame: .init(x: 0, y: 0, width: 9, height: 9))])
        let ready = DesktopEasels.requests(easel)
        var asked: [EaselShareLink.PictureRequest] = []
        // Too big at each size, so every one is tried.
        let noise = Data((0..<900_000).map { _ in UInt8.random(in: 0...255) })
        #expect(EaselShareLink.link(for: easel) { asked.append($0); return noise }?.fit == .dropped)
        #expect(Set(asked) == Set(ready) && ready.count == 13)
    }

    @Test func theInterfaceHasTheMacsMeasures() throws {
        let file = Self.root.appending(path: "desktop/ui/src/easels.json")
        if ProcessInfo.processInfo.environment["CRA_UPDATE_LOOK"] != nil { try DesktopEasels.json.write(to: file, atomically: true, encoding: .utf8) }
        #expect(try String(contentsOf: file, encoding: .utf8) == DesktopEasels.json)
        let canvas = try Self.mac("UI/Easel/EaselCanvasView.swift"), cards = try Self.mac("UI/Easel/EaselCards.swift")
        for part in ["y: CGFloat(Easel.titleTop) + 24, width: w, height: 48)", "NSRect(x: 16, y: bounds.height - 16 - EaselToolbarLayout.height", "420 / max(image.size.width", "max(14, (document.titleSize ?? 34) + step)",
                     "let new = min(96, max(10, size + step))", "onStep(4)", ".pointer: \"cursorarrow\", .image: \"photo\", .text: \"character\", .ellipse: \"circle\"", ".rectangle: \"square\", .arrow: \"arrow.up.right\", .freehand: \"scribble\"",
                     "(symbol, name) = (\"square.on.square\"", "min(32, 0.3 * length)"] { #expect(canvas.contains(part), "\(part)") }
        for part in ["dot: CGFloat = 20, pitch: CGFloat = 26", "row == 0 ? 21 : 47", "x: Self.size.width + 9, y: panelTop + (outline ? 47 : 21)", "x: Self.size.width - 5, y: panelTop + 11, width: 1", "NSRect(x: r.maxX - 17.5 - 36, y: r.maxY - barHeight / 2 - 18, width: 36, height: 36)"] {
            #expect(cards.contains(part), "\(part)")
        }
        typealias Colors = Easel.ColorPicker
        #expect(Colors.baseWidth == 180 && Colors.panelHeight == 69 && Colors.height == 75 && Colors.gap == 7 && Colors.fillWidth == 44)
    }
}
