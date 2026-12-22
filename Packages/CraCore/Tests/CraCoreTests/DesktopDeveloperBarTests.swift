import Testing
@testable import CraCore

@Suite("The developer bar on Windows and Linux")
struct DesktopDeveloperBarTests {
    private func bar(_ url: String = "http://localhost:3000/", draft: String? = nil, inSplit: Bool = false, sidebar: Bool = true, focused: Bool = true, pinned: [String] = [], offers: @escaping (String) -> Bool = { _ in true }) -> DesktopPaneBar {
        DesktopPaneBar(developer: url, draft: draft, accent: "#0A47FF", inSplit: inSplit, sidebarVisible: sidebar, focused: focused, pinned: pinned, offers: offers)
    }

    @Test("Its buttons are the Mac's, in the Mac's order") func buttons() {
        let shown = bar(pinned: ["a"])
        #expect(shown.left.isEmpty)
        #expect(shown.right.map(\.kind) == ["copyURL", "divider", "capturePortrait", "capturePage", "divider", "jsConsole", "networkPanel", "inspectElement", "extensions", "extension", "addSplit"])
        #expect(bar(sidebar: false).left.map(\.kind) == ["toggleSidebar"])
    }

    @Test("A capture this computer can't take has no button, nor a rule of its own") func offers() {
        #expect(bar(offers: { !$0.hasPrefix("capture") }).right.map(\.kind) == ["copyURL", "divider", "jsConsole", "networkPanel", "inspectElement", "extensions", "addSplit"])
        #expect(bar(offers: { $0 != "capturePortrait" }).right.map(\.kind).prefix(4) == ["copyURL", "divider", "capturePage", "divider"])
    }

    @Test("In a split, one without the focus shows the rest of its buttons under the pointer") func split() {
        let other = bar(inSplit: true, focused: false)
        #expect(other.right.filter { !$0.onHover }.map(\.kind).last == "close")
        #expect(other.right.first { $0.kind == "extensions" }?.onHover == true)
        #expect(other.right.last?.kind == "close")
    }

    @Test("It reads the whole address, or what was typed over it, after the glyph of its connection") func address() {
        #expect(bar().developer?.address == "http://localhost:3000")
        #expect(bar().developer?.glyph == .info)
        #expect(bar("https://a.test/b?c").developer?.address == "https://a.test/b?c")
        #expect(bar("https://a.test/b?c").developer?.glyph == .lock)
        #expect(bar("http://a.test/").developer?.glyph == .insecure)
        #expect(bar(draft: "localhost:4000").developer?.address == "localhost:4000")
        #expect(bar(draft: "localhost:4000").developer?.typed == true && bar().developer?.typed == nil)
    }

    @Test("Its ground is the space's colour, whatever the page's: near the one measured on Arc") func ground() {
        // JYSK's, 44/72/206 by the Mac's fit.
        let tones = DeveloperBarTones(accent: "#0A47FF")
        #expect(tones.fill.rgb.b > 0.7 && tones.fill.rgb.b > tones.fill.rgb.r * 2 && tones.fill.alpha == 1)
        #expect(bar().fill == tones.fill.css)
        #expect(bar().ink == "rgb(255 255 255 / 0.8)")
        // A black accent: #282828 over black, and #545454 at 75 % for its rules.
        let black = DeveloperBarTones(accent: "#000000")
        #expect(black.fill.css == "#282828FF")
        #expect(black.divider.css == "#545454BF")
    }

    @Test("It is 40 px tall, an ordinary one 32") func height() {
        #expect(DesktopPaneBar.height(developer: true) == 40)
        #expect(DesktopPaneBar.height(developer: false) == 32)
    }

    @Test("The sidebar keeps back, forward and refresh for it, with refresh's menu") func sidebar() {
        let top = DesktopSidebarTop(toolbarShown: true, splitShown: false, developer: true)
        #expect(top.navigation && top.refreshMenu && !top.address)
        #expect(!DesktopSidebarTop(toolbarShown: false, splitShown: false).refreshMenu)
    }
}
