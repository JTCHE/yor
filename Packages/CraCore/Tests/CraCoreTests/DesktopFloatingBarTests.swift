import Foundation
import Testing
@testable import CraCore

@Suite struct DesktopFloatingBarTests {
    private let window = CGSize(width: 1200, height: 800), card = CGRect(x: 328, y: 32, width: 862, height: 758)
    private func look(_ x: Double, _ y: Double, pressed: Bool = false, over: Bool = true, active: Bool = true) -> DesktopFloating.Look {
        .init(point: CGPoint(x: x, y: y), window: window, pressed: pressed, over: over, active: active)
    }
    private func hidden(atOnce: Bool = false, _ kind: DesktopFloatingBar.Kind = .window, titleWait: Double = 300) -> DesktopFloatingBar {
        var bar = DesktopFloatingBar()
        bar.present(kind, atOnce: atOnce, titleWait: titleWait)
        return bar
    }

    @Test func whichBarFloats() {
        var on = AppSettings()
        on.showToolbar = true
        let page = DesktopFloatingBar.Shown(url: "https://a.test/")
        #expect(DesktopFloatingBar.kind(on, page) == nil)
        on.autoHideToolbar = true
        #expect(DesktopFloatingBar.kind(on, page) == .window)
        #expect(DesktopFloatingBar.kind(on, .init(url: "https://a.test/", panes: 2)) == nil)
        #expect(DesktopFloatingBar.kind(on, .init(url: "https://a.test/", pageFullscreen: true)) == nil)
        #expect(DesktopFloatingBar.kind(on, .init()) == nil, "a tab with no page keeps its bar")
        #expect(DesktopFloatingBar.kind(on, .init(peek: true, url: "https://a.test/")) == nil, "the Peek has a setting of its own")
        (on.autoHidePeekToolbar, on.autoHideLittleWindowToolbar) = (true, true)
        #expect(DesktopFloatingBar.kind(on, .init(peek: true, url: "https://a.test/")) == .peek)
        #expect(DesktopFloatingBar.kind(on, .init(littleCard: false)) == .little && DesktopFloatingBar.kind(on, .init(littleCard: true)) == nil)
        on.showToolbar = false
        #expect(DesktopFloatingBar.kind(on, page) == nil)
    }

    @Test func thePagesTopBringsItOutAndLeavingItSendsItAway() {
        var bar = hidden()
        bar.look(look(600, 36), card: card, barHeight: 32, held: false, now: 1)
        #expect(!bar.out)
        bar.look(look(600, 36), card: card, barHeight: 32, held: false, now: 1.2)
        #expect(bar.out)
        bar.look(look(600, 79), card: card, barHeight: 32, held: false, now: 2) // 32 and 16 more
        bar.look(look(600, 79), card: card, barHeight: 32, held: false, now: 3)
        #expect(bar.out)
        bar.look(look(600, 200), card: card, barHeight: 32, held: true, now: 4)
        bar.look(look(600, 200, pressed: true), card: card, barHeight: 32, held: false, now: 5)
        #expect(bar.out)
        bar.look(look(600, 200), card: card, barHeight: 32, held: false, now: 6)
        #expect(bar.out)
        bar.look(look(600, 200), card: card, barHeight: 32, held: false, now: 6.4)
        #expect(!bar.out)
    }

    @Test func theWindowsButtonsOverThePageLeaveItAlone() {
        var bar = hidden(atOnce: true)
        bar.look(look(1100, 10), card: card, barHeight: 32, held: false, now: 1)
        #expect(!bar.out)
        bar.look(look(1100, 24), card: card, barHeight: 32, held: false, now: 2)
        #expect(bar.out)
        bar.look(look(600, 200), card: card, barHeight: 32, held: false, now: 2.01)
        #expect(!bar.out)
        #expect(DesktopFloatingBar.slide(atOnce: false) == [160, 120] && DesktopFloatingBar.slide(atOnce: true) == [60, 80])
    }

    @Test func theTitleBarHidesOverAPageWithNoToolbar() throws {
        var on = AppSettings()
        let page = DesktopFloatingBar.Shown(url: "https://a.test/", titled: true)
        #expect(on.windowButtons == .top && !DesktopFloatingBar.hidesTitle(on, page) && DesktopFloatingBar.kind(on, page) == nil)
        on.windowButtons = .hidden
        #expect(try JSONDecoder().decode(AppSettings.self, from: JSONEncoder().encode(on)).windowButtons == .hidden)
        #expect(DesktopFloatingBar.hidesTitle(on, page) && DesktopFloatingBar.kind(on, page) == .title)
        #expect(DesktopFloatingBar.kind(on, .init(url: "https://a.test/")) == nil, "the window has no buttons of its own")
        #expect(DesktopFloatingBar.kind(on, .init(titled: true)) == nil, "a tab with no page keeps it")
        #expect(DesktopFloatingBar.kind(on, .init(url: "https://a.test/", pageFullscreen: true, titled: true)) == nil)
        #expect(DesktopFloatingBar.kind(on, .init(littleCard: false, url: "https://a.test/", titled: true)) == nil)
        let peek = DesktopFloatingBar.Shown(peek: true, url: "https://a.test/", titled: true)
        #expect(DesktopFloatingBar.kind(on, peek) == .title)
        on.autoHidePeekToolbar = true
        #expect(DesktopFloatingBar.kind(on, peek) == .peek && DesktopFloatingBar.hidesTitle(on, peek), "the page under it stays where it is")
        on.showToolbar = true
        #expect(!DesktopFloatingBar.hidesTitle(on, page), "the toolbar has the window's buttons")
        on.autoHideToolbar = true
        #expect(DesktopFloatingBar.kind(on, page) == .window)
    }

    @Test func theTitleBarWaitsAsLongAsAsked() throws {
        let full = CGRect(x: 1, y: 1, width: 1198, height: 798)
        func out(after time: TimeInterval, titleWait: Double) -> Bool {
            var bar = hidden(.title, titleWait: titleWait)
            bar.look(look(600, 2), card: full, barHeight: 32, held: false, now: 1)
            bar.look(look(600, 2), card: full, barHeight: 32, held: false, now: 1 + time)
            return bar.out
        }
        #expect(out(after: 0.01, titleWait: 0))
        #expect(!out(after: 0.09, titleWait: 100) && out(after: 0.11, titleWait: 100))
        #expect(!out(after: 0.49, titleWait: 500) && out(after: 0.51, titleWait: 500))
        func read(_ json: String) throws -> Double { try JSONDecoder().decode(AppSettings.self, from: Data(json.utf8)).titleBarWait }
        #expect(try read(#"{"titleBarWait":150}"#) == 150 && read(#"{"titleBarWait":-1}"#) == 0 && read(#"{"titleBarWait":9000}"#) == 500)
        #expect(try read("{}") == AppSettings().titleBarWait && read(#"{"titleBarWait":"long"}"#) == AppSettings().titleBarWait)
    }

    @Test func aQuickPassAtTheTopLeavesTheTitleBarAway() {
        let full = CGRect(x: 1, y: 1, width: 1198, height: 798)
        var bar = hidden(atOnce: true, .title)
        bar.look(look(600, 2), card: full, barHeight: 32, held: false, now: 1)
        bar.look(look(600, 2), card: full, barHeight: 32, held: false, now: 1.25)
        #expect(!bar.out, "a toolbar would be out by now")
        bar.look(look(600, 60), card: full, barHeight: 32, held: false, now: 1.28)
        bar.look(look(600, 2), card: full, barHeight: 32, held: false, now: 1.4)
        bar.look(look(600, 2), card: full, barHeight: 32, held: false, now: 1.6)
        #expect(!bar.out, "each pass waits anew")
        bar.look(look(600, 2), card: full, barHeight: 32, held: false, now: 1.71)
        #expect(bar.out)
        bar.look(look(1190, 0), card: full, barHeight: 32, held: false, now: 5)
        #expect(bar.out, "the pointer is on its buttons")
        bar.look(look(600, 200), card: full, barHeight: 32, held: false, now: 6)
        bar.look(look(600, 200), card: full, barHeight: 32, held: false, now: 6.4)
        #expect(!bar.out)
    }

    @Test func whatHangsFromItBringsItOutAndAnotherAppSendsItAway() {
        var bar = hidden()
        bar.bringOut()
        #expect(bar.out)
        bar.resignedActive()
        #expect(!bar.out)
        bar.bringOut()
        bar.present(.peek)
        #expect(!bar.out)
        bar.look(look(600, 34, over: false), card: card, barHeight: 32, held: false, now: 1)
        bar.look(look(600, 34, over: false), card: card, barHeight: 32, held: false, now: 2)
        #expect(!bar.out, "another window is over it")
        bar.present(nil)
        bar.bringOut()
        #expect(!bar.out)
    }
}
