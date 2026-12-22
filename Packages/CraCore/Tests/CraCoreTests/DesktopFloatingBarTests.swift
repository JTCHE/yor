import Foundation
import Testing
@testable import CraCore

@Suite struct DesktopFloatingBarTests {
    private let window = CGSize(width: 1200, height: 800), card = CGRect(x: 328, y: 32, width: 862, height: 758)
    private func look(_ x: Double, _ y: Double, pressed: Bool = false, over: Bool = true, active: Bool = true) -> DesktopFloating.Look {
        .init(point: CGPoint(x: x, y: y), window: window, pressed: pressed, over: over, active: active)
    }
    private func hidden(atOnce: Bool = false, _ kind: DesktopFloatingBar.Kind = .window) -> DesktopFloatingBar {
        var bar = DesktopFloatingBar()
        bar.present(kind, atOnce: atOnce)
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
