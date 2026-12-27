@testable import CraCore
import Foundation
import Testing

struct DesktopReaderTests {
    private let page = UUID()

    @Test("A page is looked at once its load is over, and offers Reader with enough text")
    func offers() {
        var reader = DesktopReader()
        do { let early = reader.loading(page, false); #expect(!early, "nothing loaded") }
        do { let (starts, ends, again) = (reader.loading(page, true), reader.loading(page, false), reader.loading(page, false)); #expect(!starts && ends && !again) }
        #expect(reader.button(page) == .none)
        reader.found(page, score: 599)
        #expect(!reader.offers(page))
        reader.found(page, score: 600)
        reader.found(page, score: 10)
        #expect(reader.button(page) == .offered, "the second look doesn't take the first's away")
        reader.found(UUID(), score: nil)
        reader.opened(page)
        #expect(reader.button(page) == .open)
        reader.closed(page)
        #expect(reader.button(page) == .offered)
        reader.opened(page)
        reader.left(page)
        #expect(reader.button(page) == .none, "another document")
    }

    @Test("A page that loads out of sight waits until its tab shows", .bug("https://github.com/crabrowser/cra/issues/2455"))
    func waits() {
        var reader = DesktopReader()
        do { _ = reader.loading(page, true); let looked = reader.loading(page, false, shown: false); #expect(!looked) }
        #expect(reader.due([]) == [] && reader.due([page, UUID()]) == [page])
        _ = reader.loading(page, true)
        #expect(reader.due([page]) == [page], "a frame loading again doesn't hold it back")
        do { let looked = reader.looks(page, shown: true); #expect(looked && reader.due([page]).isEmpty) }
        _ = reader.looks(page, shown: false)
        reader.left(page)
        #expect(reader.due([page]).isEmpty, "another document")
    }

    @Test("Websites and files are read, Chromium's pages aren't",
          arguments: [("https://a.test/", true), ("http://a.test/", true), ("file:///a.html", true), ("chrome://settings", false), ("chrome-extension://abc/a.html", false), ("", false)])
    func reads(url: String, reads: Bool) { #expect(DesktopReader.reads(url) == reads) }

    @Test("The article's page has the Mac's rules, kept from the site's styles")
    func sheet() {
        let sheet = DesktopReader.sheet()
        #expect(sheet.contains(".page { margin: 0; padding: 56px 22px 120px; font-size: var(--size); line-height: 1.62;"))
        #expect(!sheet.contains(":root") && !sheet.contains("body {"))
        #expect(sheet.contains("main { max-width: var(--width); margin: 0 auto; overflow-wrap: break-word; }"))
        #expect(ReaderArticle(title: "", html: "", text: "").page(top: 56).contains("body { margin: 0; padding: 56px 22px 120px;"))
        let script = DesktopReader.openScript(ReaderSettings(font: .sans, size: 23, width: .wide, theme: .sepia))
        #expect(script.contains("--size: 23px; --width: 840px; --ground: #f5ecd9") && script.contains(ReaderArticle.script))
        // The passage read stays in place (upstream's 23d9b22b4): the one 32 from the top, found inside the shadow.
        let restyle = DesktopReader.restyleScript(ReaderSettings())
        #expect(restyle.contains("caretPositionFromPoint(innerWidth / 2, 32, { shadowRoots: [root] })") && restyle.contains("host.scrollTop +="))
        #expect(restyle.contains(":host { --font: ui-serif, \\\"New York\\\""))
    }

    @Test("The Aa menu shows the settings, and a pick changes one")
    func menu() throws {
        #expect(DesktopReader.look(ReaderSettings(), dark: true, menu: false) == .init(ink: "#98989e", dark: true, menu: nil))
        #expect(DesktopReader.look(ReaderSettings(theme: .sepia), dark: true, menu: false) == .init(ink: "#8c7a62", dark: false, menu: nil))
        let menu = try #require(DesktopReader.look(ReaderSettings(size: 14), dark: false, menu: true).menu)
        #expect(menu.fonts.map(\.title) == ["Serif", "Sans Serif"] && menu.fonts.map(\.on) == [true, false])
        #expect(menu.widths.map(\.title) == ["Narrow", "Medium", "Wide"] && menu.themes.map(\.title) == ["Automatic", "Light", "Sepia", "Dark"])
        #expect(menu.themes[0].dot == ["#fbfaf8", "#1c1c1e"] && menu.size == "14 pt" && !menu.shrinks && menu.grows)
        let settings = ReaderSettings()
        #expect(DesktopReader.picking("font:sans", in: settings)?.font == .sans)
        #expect(DesktopReader.picking("width:narrow", in: settings)?.width == .narrow)
        #expect(DesktopReader.picking("theme:dark", in: settings)?.theme == .dark)
        #expect(DesktopReader.picking("size:larger", in: settings)?.size == 21 && DesktopReader.picking("size:smaller", in: settings)?.size == 17)
        for wrong in ["font:comic", "size:", "width", "colour:red"] { #expect(DesktopReader.picking(wrong, in: settings) == nil) }
    }

    @Test("Reader's button is on the page's bar between the site controls and Split View, filled while it is open")
    func button() {
        let address = ToolbarAddressText(host: "a.test")
        func bar(_ reader: ToolbarComposition.ReaderButton) -> [DesktopPaneBar.Item] {
            DesktopPaneBar(empty: false, inSplit: false, sidebarVisible: true, focused: true, address: address, reader: reader).right
        }
        #expect(bar(.none).map(\.kind) == ["sites", "addSplit"])
        #expect(bar(.offered).map(\.kind) == ["sites", "reader", "addSplit"] && bar(.offered)[1].on == nil)
        #expect(bar(.open)[1].on == true)
    }
}
