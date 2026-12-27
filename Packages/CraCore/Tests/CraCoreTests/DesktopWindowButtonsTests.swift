import CraCore
import Foundation
import Testing

@Suite struct DesktopWindowButtonsTests {
    @Test func theyAreAtTheRightUnlessTheMacsAreAskedFor() {
        #expect(DesktopWindowButtons.look() == .windows)
        #expect(DesktopWindowButtons.look(asked: "circles") == .circles)
        #expect(DesktopWindowButtons.look(asked: "") == .windows && DesktopWindowButtons.look(asked: "neon") == .windows)
    }

    @Test(arguments: [(false, false, true, true), (true, false, false, false), (false, true, true, false), (true, true, false, false)])
    func anAddressIsNeverThereTwice(toolbar: Bool, split: Bool, address: Bool, navigation: Bool) {
        let top = DesktopSidebarTop(toolbarShown: toolbar, splitShown: split)
        #expect(top.address == address)
        #expect(top.navigation == navigation)
    }

    /// A page may open a window on an address it isn't let to: Chromium's about:blank#blocked. The Mac keeps it as a tab,
    /// named by its address, and never takes it for a New Tab.
    @Test func aBlockedAddressIsATabOfItsOwn() {
        let tab = SidebarItem(id: UUID(), parentID: nil, title: nil, children: [], isUnread: false, createdAt: Date(), data: .tab(TabData(url: "about:blank#blocked")))
        #expect(!tab.isEmptyTab)
        #expect(tab.displayTitle == "about:blank#blocked")
    }

    @Test func theSidebarHasThemOnlyWhereItCan() {
        var on = AppSettings()
        #expect(!DesktopWindowButtons.areInSidebar(on, titled: true, hasSidebar: true), "they are at the top right by default")
        on.windowButtons = .hidden
        #expect(!DesktopWindowButtons.areInSidebar(on, titled: true, hasSidebar: true))
        on.windowButtons = .sidebar
        #expect(DesktopWindowButtons.areInSidebar(on, titled: true, hasSidebar: true))
        #expect(!DesktopFloatingBar.hidesTitle(on, .init(url: "https://a.test/", titled: true)), "nothing slides in over the page")
        #expect(!DesktopWindowButtons.areInSidebar(on, titled: false, hasSidebar: true), "full screen, or the Mac's circles")
        #expect(!DesktopWindowButtons.areInSidebar(on, titled: true, hasSidebar: false), "a Little Window, a panel, the first launch")
        on.showToolbar = true
        #expect(!DesktopWindowButtons.areInSidebar(on, titled: true, hasSidebar: true), "the toolbar has them")
    }

    @Test func aFileOfTheSwitchBeforeReadsAsHidden() throws {
        func read(_ json: String) throws -> WindowButtonsPlace { try JSONDecoder().decode(AppSettings.self, from: Data(json.utf8)).windowButtons }
        #expect(try read("{}") == .top && read(#"{"autoHideTitleBar":true}"#) == .hidden && read(#"{"autoHideTitleBar":false}"#) == .top)
        #expect(try read(#"{"autoHideTitleBar":true,"windowButtons":"sidebar"}"#) == .sidebar && read(#"{"windowButtons":"attic"}"#) == .top)
        for place in WindowButtonsPlace.allCases {
            var on = AppSettings()
            on.windowButtons = place
            #expect(try JSONDecoder().decode(AppSettings.self, from: JSONEncoder().encode(on)).windowButtons == place)
        }
    }
}
