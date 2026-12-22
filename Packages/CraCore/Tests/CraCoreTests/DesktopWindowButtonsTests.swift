import CraCore
import Foundation
import Testing

@Suite struct DesktopWindowButtonsTests {
    @Test func windowsHasItsOwnAndLinuxTheMacs() {
        #expect(DesktopWindowButtons.look(onWindows: true) == .windows)
        #expect(DesktopWindowButtons.look(onWindows: false) == .circles)
    }

    @Test func theOtherLookCanBeAskedFor() {
        #expect(DesktopWindowButtons.look(onWindows: false, asked: "windows") == .windows)
        #expect(DesktopWindowButtons.look(onWindows: true, asked: "circles") == .circles)
        #expect(DesktopWindowButtons.look(onWindows: true, asked: "") == .windows)
        #expect(DesktopWindowButtons.look(onWindows: false, asked: "neon") == .circles)
    }

    @Test(arguments: [(false, false, true, true), (true, false, false, false), (false, true, true, false), (true, true, false, false)])
    func anAddressIsNeverThereTwice(toolbar: Bool, split: Bool, address: Bool, navigation: Bool) {
        let top = DesktopSidebarTop(toolbarShown: toolbar, splitShown: split)
        #expect(top.address == address)
        #expect(top.navigation == navigation)
    }

    @Test func besideWindowsButtonsTheToolbarIsARowOverTheWindow() {
        #expect(DesktopSidebarTop(toolbarShown: true, splitShown: false, buttons: .windows).row)
        #expect(!DesktopSidebarTop(toolbarShown: true, splitShown: false, buttons: .windows).address)
        #expect(!DesktopSidebarTop(toolbarShown: false, splitShown: true, buttons: .windows).row)
        #expect(!DesktopSidebarTop(toolbarShown: true, splitShown: false, buttons: .circles).row)
    }

    /// A page may open a window on an address it isn't let to: Chromium's about:blank#blocked. The Mac keeps it as a tab,
    /// named by its address, and never takes it for a New Tab.
    @Test func aBlockedAddressIsATabOfItsOwn() {
        let tab = SidebarItem(id: UUID(), parentID: nil, title: nil, children: [], isUnread: false, createdAt: Date(), data: .tab(TabData(url: "about:blank#blocked")))
        #expect(!tab.isEmptyTab)
        #expect(tab.displayTitle == "about:blank#blocked")
    }
}
