import CraCore
import Foundation
import Testing

struct DesktopPageTurnTests {
    private let page = UUID(), other = UUID()

    @Test("The find bar says what the page found, and nothing until it has")
    func finds() {
        var find = DesktopFind(page: page, address: "https://a.test/", query: "")
        #expect(find.trailing == .nothing)
        do { let (new, same) = (find.types("crab"), find.types("crab")); #expect(new && !same) }
        #expect(find.trailing == .nothing)
        find.found(3, active: 2)
        #expect(find.trailing == .matches("2/3"))
        find.types("crabs")
        #expect(find.trailing == .nothing, "the last word's count goes with it")
        find.found(0, active: 0)
        #expect(find.trailing == .notFound)
    }

    @Test("Find again gives the field the keys, over the page's selection")
    func opensAgain() {
        var find = DesktopFind(page: page, address: "", query: "one")
        let focus = find.focus
        find.opens(nil)
        #expect(find.focus > focus && find.query == "one")
        find.opens("two")
        #expect(find.query == "two")
    }

    @Test("Another address closes the bar; a reload searches again")
    func moves() {
        var find = DesktopFind(page: page, address: "https://a.test/", query: "one")
        do { let does = find.moved(to: "https://a.test/"); #expect(!does) }
        do { let does = find.loading(true); #expect(!does) }
        do { let does = find.loading(false); #expect(does) }
        do { let does = find.loading(false); #expect(!does, "once") }
        do { let does = find.moved(to: "https://a.test/#two"); #expect(does) }
    }

    @Test("The preview names what a click does with the keys held")
    func links() {
        var link = DesktopLink(), settings = AppSettings()
        settings.peekOnShiftClick = true
        settings.littleWindowOnOptionCommandClick = true
        link.hovers("https://a.test/one/", on: page)
        #expect(link.text(surface: .tab, inGroup: false, incognito: false, settings: settings).string == "a.test/one")
        do { let changes = link.holds(4); #expect(changes) }
        #expect(link.text(surface: .tab, inGroup: false, incognito: false, settings: settings).string == "Open https://a.test/one/ in Peek")
        #expect(link.text(surface: .tab, inGroup: false, incognito: true, settings: settings).string == "a.test/one", "no Peek in incognito")
        do { let changes = link.holds(4 | 8); #expect(!changes, "a key held repeats") }
        do { let changes = link.holds(1); #expect(changes) }
        #expect(link.text(surface: .tab, inGroup: false, incognito: false, settings: settings).trail == " in a new tab")
        do { let changes = link.holds(3); #expect(changes) }
        #expect(link.text(surface: .tab, inGroup: false, incognito: false, settings: settings).trail == " in a Little Window")
    }

    @Test("A page the pointer left for another's link takes nothing away")
    func leavesLinks() {
        var link = DesktopLink()
        link.hovers("https://a.test/", on: page)
        link.hovers("https://b.test/", on: other)
        link.hovers("", on: page)
        #expect(link.page == other)
        link.gone(page)
        #expect(link.page == other)
        link.hovers("", on: other)
        #expect(link.page == nil && link.address.isEmpty)
        do { let changes = link.holds(1); #expect(!changes, "nothing shown changes") }
    }

    @Test("The interface has the Mac's measures")
    func look() throws {
        let root = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let file = root.appending(path: "desktop/ui/src/page.json")
        if ProcessInfo.processInfo.environment["CRA_UPDATE_LOOK"] != nil { try DesktopPageLook.json.write(to: file, atomically: true, encoding: .utf8) }
        #expect(try String(contentsOf: file, encoding: .utf8) == DesktopPageLook.json)
    }
}
