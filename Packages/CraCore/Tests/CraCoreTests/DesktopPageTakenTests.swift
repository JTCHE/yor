import Testing
@testable import CraCore

struct DesktopPageTakenTests {
    @Test func theScreenAndThePointerAreSaidOnce() {
        var taken = DesktopPageTaken()
        #expect(taken.takes(1, force: false, windowWasFull: false, little: false) == "To exit full screen, press Esc.")
        #expect(taken.hasScreen)
        #expect(taken.takes(1, force: false, windowWasFull: false, little: false) == nil)
        #expect(taken.takes(2, force: false, windowWasFull: false, little: false) == "Your cursor is hidden. Press Esc to show cursor.")
        #expect(taken.takes(0, force: false, windowWasFull: false, little: false) == nil)
        #expect(!taken.hasScreen && taken.isNothing)
        #expect(taken.takes(3, force: false, windowWasFull: false, little: true) != nil)
        #expect(!taken.hasScreen)
    }

    @Test func aWindowThatWasFullScreenIsNotToldTheWayOut() {
        var taken = DesktopPageTaken()
        #expect(taken.takes(1, force: false, windowWasFull: true, little: false) == nil)
        #expect(taken.hasScreen)
        #expect(taken.takes(2, force: false, windowWasFull: true, little: false) != nil)
    }

    @Test func escTwiceLeavesAPageThatHoldsTheKeyboard() {
        var taken = DesktopPageTaken()
        #expect(taken.pressesEscape(at: 1, offerTime: 2) == nil)
        _ = taken.takes(1, force: false, windowWasFull: false, little: false)
        #expect(taken.pressesEscape(at: 1, offerTime: 2) == nil)
        _ = taken.takes(4, force: false, windowWasFull: false, little: false)
        #expect(taken.pressesEscape(at: 10, offerTime: 2) == .offerAgain)
        #expect(taken.pressesEscape(at: 13, offerTime: 2) == .offerAgain)
        #expect(taken.pressesEscape(at: 14, offerTime: 2) == .exitFullscreen)
        #expect(DesktopPageTaken.again == "Esc again to exit fullscreen")
    }

    @Test func theSitesThatOpenLinksComeByProfile() {
        let told = LinkHandlerSites.told(#"{"Default":[{"scheme":"web+a","url":"https://a.test/%s","host":"a.test","isDefault":true,"blocked":false},{"scheme":"mailto","url":"https://b.test/%s","host":"b.test","isDefault":true,"blocked":false},{"url":"x"}],"Profile 1":[]}"#)
        #expect(told["Default"]?.map(\.host) == ["b.test", "a.test"])
        #expect(told["Profile 1"] == [])
        #expect(LinkHandlerSites.told("no") == [:])
    }

    @Test func settingsHasTheTwoRows() {
        let settings = AppSettings()
        let rows = { (page: DesktopSettings.Page) in DesktopSettings.sections(page, settings).flatMap(\.rows) }
        #expect(rows(.privacy).first { $0.id == "fingerprintingProtection" }?.value == "off")
        #expect(DesktopSettings.setting("fingerprintingProtection", to: "on", in: settings)?.fingerprintingProtection == true)
        #expect(rows(.behavior).first { $0.id == "linkHandlers" }?.button == "Websites…")
    }
}
