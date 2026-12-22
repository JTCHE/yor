import CraCore
import Foundation
import Testing

@Suite struct DesktopSidePanelsTests {
    let one = UUID(), two = UUID()
    private func ask(_ kind: ExtensionSidePanelRequest.Kind, _ id: String = "crab", page: String = "panel.html", profile: String = "Default", everyTab: Bool = true) -> DesktopSidePanels.Ask {
        .init(.init(extensionID: id, profile: profile, kind: kind, url: kind == .close ? "" : "chrome-extension://\(id)/\(page)", targetID: ""), name: id.capitalized, everyTab: everyTab)
    }
    private func shown(_ panels: DesktopSidePanels, _ tab: UUID?, split: [UUID] = []) -> String? {
        panels.shown(for: tab, split: split, width: nil, gap: 8, paneMinimum: 200, columns: 1)?.key
    }

    @Test func onePanelIsForEveryTabAndAnotherForItsOwn() {
        var panels = DesktopSidePanels()
        let taken46 = panels.take(ask(.toggle), tab: one, split: [])
        #expect(taken46)
        #expect(shown(panels, one) == "window" && shown(panels, two) == "window")
        let taken70 = panels.take(ask(.open, "shell", everyTab: false), tab: two, split: [])
        #expect(taken70)
        #expect(shown(panels, two) == two.uuidString && shown(panels, one) == "window")
        #expect(panels.pages.map(\.extension).sorted() == ["crab", "shell"])
        panels.keep { $0 != two }
        #expect(panels.pages.map(\.extension) == ["crab"])
    }

    @Test func theSameButtonClosesIt() {
        var panels = DesktopSidePanels()
        panels.take(ask(.toggle), tab: one, split: [])
        panels.take(ask(.toggle), tab: two, split: [])
        #expect(panels.pages.isEmpty)
        panels.take(ask(.open), tab: one, split: [])
        let closes = [panels.close("window"), panels.close("window"), panels.close("?")]
        #expect(closes == [true, false, false])
    }

    @Test func oneTurnedOffGoesFromItsOwnProfile() {
        var panels = DesktopSidePanels()
        panels.take(ask(.open), tab: one, split: [])
        panels.drop("crab", profile: "Profile 1")
        #expect(shown(panels, one) == "window")
        panels.drop("crab", profile: "Default")
        #expect(shown(panels, one) == nil)
    }

    @Test func anotherProfilesTakesTheWindowsPlace() {
        var panels = DesktopSidePanels()
        panels.take(ask(.toggle), tab: one, split: [])
        panels.take(ask(.toggle, profile: "Profile 1"), tab: two, split: [])
        #expect(panels.pages.map(\.profile) == ["Profile 1"])
    }

    @Test func onlyAnExtensionsOwnPage() {
        var panels = DesktopSidePanels()
        let refused167 = panels.take(.init(.init(extensionID: "crab", profile: "Default", kind: .open, url: "https://crab.test/", targetID: ""), name: "", everyTab: true), tab: one, split: [])
        #expect(!refused167)
        #expect(panels.pages.isEmpty)
    }

    @Test func aSplitKeepsItsPanesWide() {
        var panels = DesktopSidePanels()
        panels.take(ask(.open), tab: one, split: [])
        let alone = panels.shown(for: one, split: [], width: 500, gap: 8, paneMinimum: 250, columns: 1)
        #expect(alone?.width == 500 && alone?.pages == 400 && alone?.name == "Crab")
        #expect(panels.shown(for: one, split: [one, two], width: nil, gap: 8, paneMinimum: 250, columns: 2)?.pages == 508)
    }
}
