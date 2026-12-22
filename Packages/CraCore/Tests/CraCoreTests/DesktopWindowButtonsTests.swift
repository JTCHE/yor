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
}
