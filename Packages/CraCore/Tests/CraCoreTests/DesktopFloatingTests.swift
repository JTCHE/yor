import Foundation
import Testing
@testable import CraCore

@Suite struct DesktopFloatingTests {
    private let window = CGSize(width: 1200, height: 800)
    private func hidden() -> DesktopFloating {
        var f = DesktopFloating()
        f.present(.hidden)
        return f
    }
    private func look(_ x: Double, _ y: Double = 400, pressed: Bool = false, over: Bool = true, active: Bool = true) -> DesktopFloating.Look {
        .init(point: CGPoint(x: x, y: y), window: window, pressed: pressed, over: over, active: active)
    }

    @Test func thePointerRestingAtTheEdgeBringsItOutAndLeavingSendsItBack() {
        let arc = FloatingSidebarGeometry.revealDwell
        var f = hidden()
        f.look(look(3), sidebarWidth: 264, wait: arc, now: 10)
        #expect(!f.out)
        f.look(look(3), sidebarWidth: 264, wait: arc, now: 10.05)
        f.look(look(400), sidebarWidth: 264, wait: arc, now: 10.06) // brushed
        f.look(look(3), sidebarWidth: 264, wait: arc, now: 10.11)
        #expect(!f.out)
        f.look(look(3), sidebarWidth: 264, wait: arc, now: 10.22)
        #expect(f.out && !f.placed)
        f.look(look(345), sidebarWidth: 264, now: 11) // 264 + 5 + 76
        #expect(f.out)
        f.look(look(346, pressed: true), sidebarWidth: 264, now: 11)
        #expect(f.out)
        f.look(look(346), sidebarWidth: 264, now: 11)
        #expect(!f.out)
        f.look(look(3), sidebarWidth: 264, now: 12) // at once unless told otherwise
        #expect(f.out)
    }

    @Test func thrownPastTheEdgeOnlyInTheWindowInUse() {
        for active in [true, false] {
            var f = hidden()
            f.look(look(300, active: active), sidebarWidth: 264, now: 1)
            f.look(look(-60, active: active), sidebarWidth: 264, now: 1.03)
            f.look(look(-60, active: active), sidebarWidth: 264, now: 1.13)
            #expect(f.out == active)
        }
    }

    @Test func withoutWaitingItComesOutAtOnceForAPointerThrownPastTheEdge() {
        for (wait, out) in [(0, true), (FloatingSidebarGeometry.revealDwell, false)] {
            var f = hidden()
            f.look(look(300), sidebarWidth: 264, wait: wait, now: 1)
            f.look(look(-60), sidebarWidth: 264, wait: wait, now: 1.03)
            #expect(f.out == out)
        }
        // From beside the window it is no throw.
        var f = hidden()
        f.look(look(-200), sidebarWidth: 264, now: 1)
        f.look(look(-60), sidebarWidth: 264, now: 1.03)
        #expect(!f.out)
    }

    @Test func notUnderADialogNorUnderAnotherWindow() {
        var f = hidden()
        for t in [1.0, 2] { f.look(look(3), sidebarWidth: 264, sheet: true, now: t) }
        #expect(!f.out)
        for t in [3.0, 4] { f.look(look(3, over: false), sidebarWidth: 264, now: t) }
        #expect(!f.out)
        for t in [5.0, 6] { f.look(look(3), sidebarWidth: 264, now: t) }
        f.sheetCameUp(heldOpen: true)
        #expect(f.out)
        f.sheetCameUp(heldOpen: false)
        #expect(!f.out)
    }

    @Test func whatHangsFromItKeepsIt() {
        var f = hidden()
        for t in [1.0, 2] { f.look(look(3), sidebarWidth: 264, now: t) }
        f.look(look(900), sidebarWidth: 264, keepOut: .init(siteControlsOpen: true), now: 3)
        #expect(f.out)
        f.look(look(900), sidebarWidth: 264, now: 4)
        #expect(!f.out)
    }

    @Test func aWindowWithNoTabHoldsItOutInPlace() {
        var f = DesktopFloating()
        #expect(!f.tracks)
        f.present(.heldOpen)
        #expect(f.out && f.placed && f.tracks)
        f.look(look(900), sidebarWidth: 264, mayRetract: false, now: 1)
        #expect(f.out)
        f.present(.hidden) // a tab opened: the pointer decides
        #expect(f.out)
        f.look(look(900), sidebarWidth: 264, now: 2)
        #expect(!f.out)
        f.present(.heldOpen)
        f.present(.docked)
        #expect(!f.out && !f.tracks)
    }

    @Test func revealCurrentTabHoldsItThreeSeconds() {
        var f = hidden()
        f.revealByKey(now: 1)
        f.look(look(900), sidebarWidth: 264, now: 3.9)
        #expect(f.out && f.byKey)
        f.look(look(900), sidebarWidth: 264, now: 4.1)
        #expect(!f.out)
        f.revealByKey(now: 5)
        f.revealByKey(now: 6) // each press toggles it
        #expect(!f.out)
        f.revealByKey(now: 7)
        #expect(f.escape() && !f.out && !f.escape())
        f.revealByKey(now: 8)
        f.look(look(100, pressed: true), sidebarWidth: 264, now: 8.1)
        #expect(f.out)
        f.look(look(900, pressed: true), sidebarWidth: 264, now: 8.2)
        #expect(!f.out)
        for t in [9.0, 10] { f.look(look(3), sidebarWidth: 264, now: t) }
        #expect(f.out && !f.escape()) // out for the pointer, it keeps to the pointer
    }

    @Test func anotherAppInFrontSendsItBackWithThePointerBesideTheWindow() {
        var f = hidden()
        for t in [1.0, 2] { f.look(look(3), sidebarWidth: 264, now: t) }
        f.resignedActive(mayRetract: true)
        #expect(f.out)
        f.look(look(-100), sidebarWidth: 264, now: 3)
        #expect(f.out)
        f.resignedActive(mayRetract: true)
        #expect(!f.out)
    }

    @Test func itRestsFivePointsIn() {
        #expect(DesktopFloating.Place().frame(width: 264, window: window) == CGRect(x: 5, y: 5, width: 264, height: 790))
        let right = DesktopFloating.Place(side: .right)
        #expect(right.frame(width: 264, window: window) == CGRect(x: 1200 - 5 - 264, y: 5, width: 264, height: 790))
        // A page closer to the edge has it closer too; one that fills the window leaves it Arc's five points.
        #expect(DesktopFloating.Place(pageMargin: 2).margin == 2 && DesktopFloating.Place(pageMargin: 0, fills: true).margin == 5)
        #expect(DesktopFloating.Place().corner(card: 6) == Double(FloatingSidebarGeometry.cornerRadius(rest: 5, cardInset: CGFloat(PageMargin.arc), cardRadius: 6)))
    }

    @Test func onTheRightThePointerReachesForTheOtherEdge() {
        let right = DesktopFloating.Place(side: .right)
        var f = hidden()
        f.look(look(3), sidebarWidth: 264, place: right, now: 1)
        #expect(!f.out)
        f.look(look(1197), sidebarWidth: 264, place: right, now: 2)
        #expect(f.out)
        f.look(look(1200 - 345), sidebarWidth: 264, place: right, now: 3)
        #expect(f.out)
        f.look(look(1200 - 346), sidebarWidth: 264, place: right, now: 4)
        #expect(!f.out)
    }

    @Test func aPageThatFillsTheWindowLeavesItAThinnerEdge() {
        for (fills, out) in [(false, true), (true, false)] {
            var f = hidden()
            f.look(look(8), sidebarWidth: 264, place: .init(fills: fills), now: 1)
            #expect(f.out == out)
        }
    }

    /// A touch screen: no pointer rests at the edge.
    @Test func aFingerFromTheEdgeBringsItOutAndOneOnThePageSendsItBack() {
        let window = CGSize(width: 1200, height: 800)
        func swiped(_ x: Double, side: SidebarSide = .left, sheet: Bool = false) -> DesktopFloating {
            var it = DesktopFloating()
            it.present(.hidden)
            it.swipedIn(from: CGPoint(x: x, y: 400), window: window, sheet: sheet, place: .init(side: side))
            return it
        }
        #expect(swiped(20).out && swiped(1180, side: .right).out)
        #expect(!swiped(40).out && !swiped(20, side: .right).out && !swiped(20, sheet: true).out)
        var it = swiped(20)
        func finger(_ x: Double) { it.look(.init(point: CGPoint(x: x, y: 400), window: window, pressed: true, finger: true), sidebarWidth: 240, now: 1) }
        // The mouse rests over the page, as it did.
        for now in 1 ... 5 { it.look(.init(point: CGPoint(x: 900, y: 100), window: window), sidebarWidth: 240, now: Double(now)) }
        finger(100)
        #expect(it.out)
        finger(700)
        #expect(!it.out)
        // A finger at the edge is no pointer: only a swipe brings it out.
        finger(2)
        #expect(!it.out)
        // The mouse moves: it decides again.
        it = swiped(20)
        it.look(.init(point: CGPoint(x: 900, y: 100), window: window), sidebarWidth: 240, now: 1)
        it.look(.init(point: CGPoint(x: 901, y: 100), window: window), sidebarWidth: 240, now: 9)
        #expect(!it.out)
    }
}
