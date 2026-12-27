@testable import CraCore
import Foundation
import Testing

/// #expect takes no mutating call.
@dynamicMemberLookup private final class Edited {
    var it: DesktopBoostEditor
    init(_ boost: Boost) { it = .init(boost) }
    subscript<T>(dynamicMember path: KeyPath<DesktopBoostEditor, T>) -> T { it[keyPath: path] }
    func edit(_ action: String, text: String? = nil, n: Int? = nil, x: Double? = nil, y: Double? = nil) -> Bool { it.edit(action, text: text, n: n, x: x, y: y) }
}

@Suite struct DesktopBoostsTests {
    private static let root = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    private static func mac(_ file: String) throws -> String { try String(contentsOf: root.appending(path: "Sources/Cra/\(file)"), encoding: .utf8) }

    @Test func theLibraryListsThemBySiteAndFindsThem() {
        var b = Boost(host: "b.example", name: "Calm"), a = Boost(host: "www.a.example")
        a.enabled = false
        b.invert = true
        let rows = DesktopBoosts.rows([b, a, BuiltInBoosts.webStore], query: "")
        #expect(rows.map(\.host) == ["a.example", "b.example", BuiltInBoosts.webStore.host])
        #expect(rows.map(\.on) == [false, true, true] && rows.map(\.builtIn) == [false, false, true])
        #expect(rows[0].canShare == false && rows[1].canShare)
        #expect(DesktopBoosts.rows([b, a], query: " CALM ").map(\.name) == ["Calm"])
        #expect(DesktopBoosts.rows([b, a], query: "a.ex").map(\.host) == ["a.example"])
        #expect(DesktopBoosts.onSite("https://sub.a.example/x", [b, a]).map(\.host) == ["a.example"])
    }

    @Test func theWordsAreTheMacs() throws {
        let library = try Self.mac("UI/Sidebar/LibraryView.swift")
        #expect(DesktopBoosts.empty(any: true) == ("No matches", nil))
        let none = DesktopBoosts.empty(any: false)
        #expect(library.contains("\"\(none.title)\"") && library.contains("\"\(none.detail!)\""))
        let editor = try Self.mac("UI/Boosts/BoostEditor.swift")
        for dialog in [DesktopDialog.renameBoost("x"), .deleteBoost(host: "x")] { #expect(editor.contains("\"\(dialog.title)\"") && editor.contains("\"\(dialog.actions.buttons[0].title)\"")) }
        #expect(DesktopDialog.deleteBoost(host: "a.example").message == "Its changes to a.example go away.")
        let settings = try Self.mac("UI/Settings/DesignPages.swift")
        #expect(settings.contains("\"\(DesktopSettings.sections(.pages, AppSettings()).flatMap(\.rows)[0].title)\""))
    }

    @Test(.bug("https://github.com/crabrowser/cra/issues/2320")) func oneThatIsOffShowsWhileItsEditorIsOpen() throws {
        var off = Boost(host: "a.example")
        (off.css, off.js, off.enabled) = ("p { color: red }", "one()", false)
        #expect(DesktopBoosts.page("https://a.example/", [off], engineTints: true) == nil)
        let page = try #require(DesktopBoosts.page("https://a.example/", [off], previewing: off.id, engineTints: true))
        #expect(page.css.hasSuffix("p { color: red }") && page.js.isEmpty)
    }

    @Test func aPageGetsEveryBoostOnForItsSite() throws {
        var a = Boost(host: "a.example"), off = Boost(host: "a.example")
        (a.css, a.js, a.strength, off.css, off.enabled) = ("p { color: red }", "one()", 0.5, "no", false)
        #expect(DesktopBoosts.page("https://b.example/", [a], engineTints: false) == nil)
        let page = try #require(DesktopBoosts.page("https://www.a.example/x", [a, off], engineTints: false))
        #expect(page.css.contains("sepia(") && page.css.hasSuffix("p { color: red }") && !page.css.contains("no"))
        #expect(page.js == "one()" && page.tint == nil)
        let tinted = try #require(DesktopBoosts.page("https://a.example/", [a], engineTints: true))
        #expect(!tinted.css.contains("sepia(") && tinted.tint == a.tint?.engineString)
    }

    /// Without the Mac's fonts a serif stays a serif; the user's own CSS is never touched.
    @Test func aMissingFontKeepsItsKind() {
        var b = Boost(host: "a.example")
        b.font = Boost.fonts.firstIndex(of: "Menlo")
        b.css = "code { font-family: \"Menlo\", sans-serif }"
        #expect(DesktopBoosts.stylesheet(b, engineTints: false) == "body, body * { font-family: \"Menlo\", monospace !important; }\n" + b.css)
        b.font = Boost.fonts.firstIndex(of: "Futura")
        #expect(DesktopBoosts.stylesheet(b, engineTints: false).contains("\"Futura\", sans-serif"))
        for i in Boost.fonts.indices {
            b.font = i
            #expect(DesktopBoosts.stylesheet(b, engineTints: false).contains(DesktopBoosts.family(i)))
        }
    }

    @Test func aLinkIsAskedAboutFirst() throws {
        var b = Boost(host: "a.example", name: "Calm")
        b.invert = true
        let link = try #require(SharedBoost(b).installURL)
        #expect(DesktopBoosts.isLink(link) && DesktopBoosts.isLink("CRA-BOOST:x") && !DesktopBoosts.isLink("https://a.example/"))
        let new = DesktopBoosts.offer(link, boosts: [], boostsOn: true)
        #expect(new.dialog.title == "Add the “Calm” Boost to a.example?" && new.dialog.message == "It changes how a.example looks. No code runs.")
        #expect(new.dialog.actions.buttons.map(\.title) == ["Add Boost", "Cancel"] && new.boost?.invert == true)
        let again = DesktopBoosts.offer(link, boosts: [b], boostsOn: false)
        #expect(again.dialog.actions.buttons[0].title == "Replace Boost" && again.boost?.id == b.id)
        #expect(again.dialog.message == "It changes how a.example looks. No code runs. Boosts are turned off; adding this turns them on."
            + "\n\nYou already have a Boost by this name for a.example; this replaces it.")
        let broken = DesktopBoosts.offer("cra-boost:nothing", boosts: [], boostsOn: true)
        #expect(broken.boost == nil && broken.dialog.title == "This Boost Link Doesn’t Work")
        let mac = try Self.mac("Services/BoostInstall.swift")
        for words in ["This Boost Link Doesn’t Work", "It may have been cut short when it was copied.", "Boosts are turned off; adding this turns them on.", "Add Boost", "Replace Boost"] { #expect(mac.contains("\"\(words)\"")) }
    }

    @Test func sharingCopiesTheLookAlone() throws {
        var b = Boost(host: "a.example", name: "Calm")
        #expect(DesktopBoosts.share(b).link == nil && DesktopBoosts.share(b).toast == "This Boost Doesn’t Change Anything Yet")
        b.invert = true
        #expect(DesktopBoosts.share(b).toast == "Copied Boost URL")
        b.js = "alert(1)"
        let shared = DesktopBoosts.share(b)
        #expect(shared.toast == "Copied Boost URL, Without Its JavaScript")
        #expect(SharedBoost.from(link: try #require(shared.link))?.boost().js == "")
        b.css = "@import url(https://a.example/x.css);"
        #expect(DesktopBoosts.share(b).link == nil && DesktopBoosts.share(b).toast == "This Boost Can’t Be Shared")
    }

    @Test func eachEditIsAStepBack() {
        let first = Boost(host: "a.example", name: "Calm")
        let e = Edited(first)
        #expect(!e.edit("undo") && !e.state.canUndo)
        for (action, n, x) in [("invert", nil, nil), ("contrast", nil, 70), ("brightness", nil, 30), ("saturation", nil, 0), ("font", 3, nil), ("size", 4, nil), ("case", 1, nil)] as [(String, Int?, Double?)] {
            #expect(e.edit(action, n: n, x: x), "\(action)")
        }
        #expect(e.boost.invert && e.boost.contrast == 70 && e.boost.brightness == 30 && e.boost.saturation == 0 && e.boost.font == 3 && e.boost.textScale == 1.25 && e.boost.textCase == .upper)
        #expect(e.history.count == 7 && !e.state.plain)
        #expect(e.edit("font", n: 3) && e.boost.font == nil)
        #expect(e.edit("undo") && e.boost.font == 3)
        #expect(e.edit("colors") && e.state.plain && e.boost.font == 3)
        #expect(e.edit("reset") && e.boost == first)
        #expect(e.edit("shuffle") && (0.3...0.8).contains(e.boost.strength) && e.boost.font != nil)
        #expect(e.edit("rename", text: "Warm") && !e.edit("rename", text: "") && e.boost.name == "Warm")
        #expect(!e.edit("contrast", x: 101) && !e.edit("font", n: Boost.fonts.count) && !e.edit("size", n: 9) && !e.edit("nothing"))
        let steps = e.history.count
        #expect(e.edit("css", text: "p{}") && e.edit("js", text: "a()") && e.history.count == steps && e.boost.css == "p{}")
        #expect(e.state.text == "p{}")
        e.it.show(js: true)
        #expect(e.state.text == "a()")
    }

    /// Size and Case step on, and say where they are in Arc's colours; Code says what it has.
    @Test func sizeAndCaseStepOnAndSayWhereTheyAre() throws {
        let e = Edited(Boost(host: "a.example")), editor = try Self.mac("UI/Boosts/BoostEditor.swift")
        #expect(e.state.size == nil && e.state.letters == nil && e.state.written.isEmpty)
        var says: [String] = [], letters: [String] = []
        for _ in 0..<5 { _ = e.edit("nextSize"); says.append(e.state.size.map { "\($0.text) \($0.colour)" } ?? "") }
        #expect(says == ["110% #FFA012", "125% #FF631E", "150% #FF201D", "90% #2500EB", ""])
        for _ in 0..<4 { _ = e.edit("nextCase"); letters.append(e.state.letters.map { "\($0.text) \($0.colour)" } ?? "") }
        #expect(letters == ["AA #FFA012", "aa #FF631E", "Aa #FF201D", ""])
        for shade in ["#2500EB", "#FFA012", "#FF631E", "#FF201D"] { #expect(editor.contains("\"\(shade)\"")) }
        _ = e.edit("css", text: "p{}")
        #expect(e.state.written == "CSS")
        _ = e.edit("js", text: "a()")
        #expect(e.state.written == "CSS + JS")
    }

    /// The code's colours and what can follow the caret are told with its text, in UTF-16 as the interface counts.
    @Test func theCodeIsInItsColoursAndOffersWhatFollows() {
        let e = Edited(Boost(host: "a.example")), css = "/* é😀 */ p { color: #ff0000; dis"
        _ = e.edit("css", text: css, n: css.utf16.count)
        #expect(e.state.spans.isEmpty && e.state.choices == nil, "nothing is worked out while the code is not on show")
        e.it.show(code: true)
        let text = css as NSString
        let parts = stride(from: 0, to: e.state.spans.count, by: 3).map { i in
            let s = e.state.spans
            return "\(DesktopBoostEditor.kinds[s[i]]) \(text.substring(with: NSRange(location: s[i + 1], length: s[i + 2] - s[i + 1])))"
        }
        #expect(parts == ["comment /* é😀 */", "selector p", "property color", "hex #ff0000"])
        #expect(e.edit("suggest", n: css.utf16.count) && e.state.choices == .init(at: css.utf16.count, prefix: "dis", rows: ["display"]))
        _ = e.edit("suggest", n: 3)
        #expect(e.state.choices == nil, "not in a comment")
        _ = e.edit("suggest", n: 999)
        #expect(e.state.choices == nil)
        // A script has its own, and Back its style sheet again.
        e.it.show(js: true)
        #expect(e.state.spans.isEmpty)
        _ = e.edit("js", text: "docu", n: 4)
        #expect(e.state.choices?.rows.first == "document")
        e.it.show(code: false)
        #expect(!e.js && e.state.choices == nil)
    }

    /// Reset leaves grey what an inverted page alone has coloured [ColorWheel, active].
    @Test func theWheelIsGreyUntilAColourChanges() {
        let e = Edited(Boost(host: "a.example"))
        #expect(!e.state.wheel.tinted)
        _ = e.edit("contrast", x: 60)
        #expect(e.state.wheel.tinted && e.state.wheel.tint != Edited(Boost(host: "a.example")).state.wheel.tint)
        _ = e.edit("colors")
        #expect(!e.state.wheel.tinted)
    }

    @Test func theWheelMovesTheHandleUnderThePress() {
        let e = Edited(Boost(host: "a.example"))
        #expect(!e.edit("drag", x: 0, y: 0))
        #expect(e.edit("press", x: 40, y: 0) && e.edit("drag", x: 0, y: 28) && e.edit("release") && !e.edit("drag", x: 1, y: 1))
        #expect(abs(e.boost.hue - 0.25) < 1e-9 && abs(e.boost.strength - 0.5) < 1e-9 && e.boost.darkHue == BoostWheel.accentOffset)
        let small = e.state.wheel.small
        #expect(e.edit("press", x: small[0], y: small[1]) && e.edit("drag", x: 0, y: -28))
        #expect(abs(e.boost.hue - 0.25) < 1e-9 && abs(e.boost.darkHue - 0.5) < 1e-9 && e.state.wheel.tinted)
    }

    @Test func zapAndThePickerEndEachOther() {
        let e = Edited(Boost(host: "a.example"))
        e.it.zap([])
        #expect(!e.state.canUndo)
        e.it.zapping(true)
        e.it.zap(["#a", ".b", "#a"])
        #expect(e.boost.zapped == ["#a", ".b"] && e.zapping)
        e.it.picking(true)
        #expect(e.picking && !e.zapping)
        e.it.zapping(true)
        #expect(!e.picking && e.edit("unzap", n: 0) && e.boost.zapped == [".b"] && !e.edit("unzap", n: 4))
        e.it.show(code: true)
        e.it.picking(true)
        e.it.show(code: false)
        #expect(!e.picking && !e.code)
    }

    @Test func theShelfIsInTheThemesColours() {
        let light = DesktopZapShelf(theme: SpaceTheme(colors: ["#F8D558"], intensity: 0.5, noise: 0, appearance: "light").resolved(systemDark: false), toolbar: nil)
        #expect(light.bar == "rgb(255 255 255)" && light.separator == "rgb(0 0 0 / 0.1)" && light.text == light.ink && light.cream != light.creamHover)
        let dark = DesktopZapShelf(theme: SpaceTheme(colors: ["#F8D558"], intensity: 0.5, noise: 0, appearance: "dark").resolved(systemDark: true), toolbar: "#222222")
        #expect(dark.bar == "rgb(34 34 34)" && dark.separator == "rgb(255 255 255 / 0.1)" && dark.text.hasSuffix(" / 0.9)"))
    }

    @Test func theInterfaceHasTheMacsMeasures() throws {
        let file = Self.root.appending(path: "desktop/ui/src/boosts.json")
        if ProcessInfo.processInfo.environment["CRA_UPDATE_LOOK"] != nil { try DesktopBoosts.json.write(to: file, atomically: true, encoding: .utf8) }
        #expect(try String(contentsOf: file, encoding: .utf8) == DesktopBoosts.json)
        let editor = try Self.mac("UI/Boosts/BoostEditor.swift")
        for part in ["var x = f.maxX - 10 - 183", "NSRect(x: x, y: f.maxY - 215 - 588, width: 183, height: 588)", "onWidth(on ? 480 : 183)", ".frame(width: 147, height: 147)",
                     "[0.8, 0.9, 1, 1.1, 1.25, 1.5]", "Color(white: 0.85), Color(white: 0.22), Color(white: 0.37), Color(white: 0.37),", "Color(white: 0.37), Color(white: 0.64), Color(white: 0.87), Color(white: 0.85), Color(white: 0.85)"] {
            #expect(editor.contains(part), "\(part)")
        }
        #expect(DesktopBoostEditor.sizes == [0.8, 0.9, 1, 1.1, 1.25, 1.5] && DesktopBoosts.Look().fonts.map(\.at) == Boost.editorFontIndices && Boost.editorFontIndices.count == 20)
    }
}
