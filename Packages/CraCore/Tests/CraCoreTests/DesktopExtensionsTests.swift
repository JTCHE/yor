@testable import CraCore
import Foundation
import Testing

@Suite struct DesktopExtensionsTests {
    private func some() -> DesktopExtensions {
        var it = DesktopExtensions()
        it.reports = [.init(id: "c", name: "Coral"), .init(id: "a", name: "anchor", options: true, fromWebStore: true), .init(id: "b", name: "Buoy")]
        return it
    }

    @Test func pinnedFirstThenByName() {
        var it = some()
        #expect(it.tiles.map(\.id) == ["a", "b", "c"])
        it.togglePin("c")
        #expect(it.tiles.map(\.id) == ["c", "a", "b"])
        #expect(it.tiles.map(\.pinned) == [true, false, false])
        it.togglePin("c")
        #expect(it.tiles.map(\.id) == ["a", "b", "c"])
    }

    @Test func thePickerRingsOneAfterAnother() {
        var it = some()
        #expect(it.picked == nil)
        it.picker = ExtensionPicker()
        #expect(it.tiles.map(\.ringed) == [true, false, false])
        for _ in 0..<2 { it.picker?.press() }
        #expect(it.picked == "c")
        it.picker?.press()
        #expect(it.picked == "a")
        it.reports = []
        #expect(it.picked == nil)
    }

    @Test func aTilesMenuIsTheMacs() {
        let rows = some().tiles.map { $0.menu.map { $0.map(\.title) } }
        #expect(rows[0] == [["anchor"], ["Options", "Remove from Cra", "Pin"], ["Manage Extension", "View Web Permissions"]])
        #expect(rows[1] == [["Buoy"], ["Remove from Cra", "Pin"], ["Manage Extension", "View Web Permissions"]])
        #expect(some().tiles[0].menu[0][0].action == "store")
        #expect(some().tiles[1].menu[0][0].action == "")
    }

    @Test func menuPages() {
        #expect(DesktopExtensions.page("manage", id: "x") == "chrome://extensions/?id=x")
        #expect(DesktopExtensions.page("store", id: "x") == "https://chromewebstore.google.com/detail/x")
        #expect(DesktopExtensions.page("permissions", id: "x")?.hasPrefix("chrome://settings/content/siteDetails") == true)
        #expect(DesktopExtensions.page("remove", id: "x") == nil)
    }

    @Test func theMoreMenu() {
        let more = DesktopExtensions.more(boosts: true)
        #expect(more.map { $0.map(\.title) } == [["Clear Cache", "Clear Cookies", "Clear Site Data"], ["Manage Boosts…", "New Boost…"],
                                                                   ["Manage Extensions…", "Add Extension…"], ["All Site Settings"]])
        #expect(more[0].map(\.action) == ["clearCache", "clearCookies", "clearSiteData"] && more[1].map(\.action) == ["manageBoosts", "newBoost"])
        #expect(DesktopExtensions.more(boosts: false)[1].map(\.action) == ["manageBoosts", ""])
    }
}
