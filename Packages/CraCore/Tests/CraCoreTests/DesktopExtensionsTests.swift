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

    /// Dragged to another's place, or by the keys.
    @Test func aPinnedOneTakesAnothersPlace() {
        var it = some()
        for id in ["a", "b", "c"] { it.togglePin(id) }
        #expect(it.movePin("a", onto: "c") && it.tiles.map(\.id) == ["b", "c", "a"])
        #expect(it.movePin("a", onto: "b") && it.tiles.map(\.id) == ["a", "b", "c"])
        it.togglePin("c")
        #expect(!it.movePin("a", onto: "c") && !it.movePin("c", onto: "a") && !it.movePin("a", onto: "a"))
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

    @Test func anExtensionsOwnRowsAndItsAccessToTheSite() {
        let own: [DesktopExtensions.OwnItem] = [.init(id: "slock", title: "Lock", off: true), .init(), .init(id: "7", title: "Mode", under: [.init(id: "sday", title: "Day", on: true), .init(id: "snight", title: "Night")])]
        var it = DesktopExtensions()
        it.reports = [.init(id: "a", name: "Anchor", items: own, access: .init(site: "sea.example", current: "onSite", enabled: ["onClick", "onSite"]))]
        let menu = it.tiles[0].menu
        #expect(menu.map { $0.map(\.title) } == [["Anchor"], ["Lock"], ["Mode"], ["This Can Read and Change Site Data"], ["Remove from Cra", "Pin"], ["Manage Extension", "View Web Permissions"]])
        #expect(menu[1][0].action == "")
        #expect(menu[2][0].under == [[.init(action: "item:sday", title: "Day", on: true), .init(action: "item:snight", title: "Night")]])
        #expect(menu[3][0].under == [[.init(action: "access:onClick", title: "When You Click the Extension"), .init(action: "access:onSite", title: "On sea.example", on: true), .init(action: "", title: "On All Sites")],
                                     [.init(action: "learnMore", title: "Learn More About Site Access")]])
        it.reports[0].access = .init(cantAccess: true)
        #expect(it.tiles[0].menu[3] == [.init(action: "", title: "Can't Read or Change Site's Data")])
        #expect(DesktopExtensions.page("learnMore", id: "a") == ExtensionSiteAccess.learnMorePage)
    }

    @Test func theCommandBarListsThem() {
        #expect(ExtensionCommand.offered(some().commands).map(\.name) == ["Coral", "anchor", "Buoy"])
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
