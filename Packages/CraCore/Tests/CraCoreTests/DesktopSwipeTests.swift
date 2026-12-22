import Foundation
import Testing
@testable import CraCore

/// What the swipes over the sidebar answer, written for the interface's port of them (desktop/ui/src/swipe.ts).
@Suite struct DesktopSwipeTests {
    @Test func theInterfaceSwipesAsCraCore() throws {
        func n(_ x: CGFloat) -> Double { (Double(x) * 1e6).rounded() / 1e6 }
        let moves: [(TimeInterval, CGFloat)] = [(0, 4), (0.008, 9), (0.016, 14), (0.024, 11)]
        let samples: [String: Any] = [
            "settle": [(CGFloat(0.4), CGFloat(0)), (-0.7, 3), (0.1, -5)].flatMap { x, v in
                [CGFloat(0.016), 0.05, 0.12].map { t in [n(x), n(v), n(t), n(LibrarySwipe.settle(from: x, velocity: v, to: 0, at: t)), n(LibrarySwipe.settleVelocity(from: x, velocity: v, to: 0, at: t))] }
            },
            "pages": [CGFloat(-300), -20, 0, 70, 900].map { [n($0), n(SpaceSwipeLanding.pages(travel: $0, width: 328))] },
            "speed": [n(SpaceSwipeLanding.velocity(moved: 38, span: 0.024, width: 328)), n(SpaceSwipeLanding.velocity(moved: 38, span: 0.002, width: 328))],
            "landing": [CGFloat(-0.7), -0.2, 0.3, 0.6].flatMap { at in [CGFloat(-2), 0, 0.5, 1].flatMap { v in [(-1, 1), (0, 1), (-1, 0)].map { [n(at), n(v), Double($0.0), Double($0.1), Double(SpaceSwipeLanding.step(position: at, velocity: v, pages: $0.0...$0.1))] } } },
            "reveal": [CGFloat(0), 1, 0.4].flatMap { from in [CGFloat(-900), -100, 60, 500, 1400].map { t -> [Any] in [n(from), n(t), LibrarySwipe.reveal(from: from, travel: t, width: 405).map(n) as Any? ?? NSNull()] } },
            "librarySpeed": n(LibrarySwipe.velocity(samples: moves.map { (time: $0.0, dx: $0.1) }, width: 405)),
            "libraryTarget": [CGFloat(0.2), 0.6].flatMap { r in [CGFloat(-0.4), 0, 0.1, 0.4].map { [n(r), n($0), n(LibrarySwipe.target(reveal: r, velocity: $0))] } },
            "under": [CGFloat(0), 0.05, 0.13, 0.34, 0.42, 0.5, 1].map { [n($0), n(LibrarySwipe.contentAlpha(reveal: $0))] },
            "overscroll": [CGFloat(0), 40, 200, 400, 900].map { [n($0), n(NewSpaceSwipe.overscroll(travel: $0, page: 328))] },
            "plus": [CGFloat(0), 0.1, 0.5, 1, 1.1].map { v in
                let strip = CGSize(width: NewSpaceSwipe.stripWidth, height: 600)
                return [n(v), n(NewSpaceSwipe.discFrame(shown: v, strip: strip).minX), n(NewSpaceSwipe.discAlpha(shown: v)), n(NewSpaceSwipe.bulgeFrame(shown: v, strip: strip).minX), n(NewSpaceSwipe.bulgeOpacity(shown: v))]
            },
            "ring": [CGFloat(0), 10, 22.4, 22.5, 40].map { [n($0), n(NewSpaceSwipe.progress(overscroll: $0)), NewSpaceSwipe.isActivated(overscroll: $0) ? 1 : 0] },
            "plusSpring": [0.016, 0.1, 0.3].map { dt in
                var s = NewSpaceSwipe.Spring(value: 1, velocity: 0)
                s.advance(toward: 0, by: dt)
                return [dt, n(s.value), n(s.velocity)]
            },
            "wheel": {
                var wheel = WheelSpaceSwitch()
                return [(-3.0, 1.0), (-3, 1.1), (3, 1.3), (0.6, 2), (0.6, 2.04), (0.6, 3), (0.6, 3.2), (0, 4)].map { [$0.0, $0.1, Double(wheel.step(dx: $0.0, inverted: false, at: $0.1))] }
            }(),
            "lines": [(3, 0, false), (0, 3, false), (0, 3, true), (1, 3, true), (0, 0, true)].map { x, y, shift -> [Any] in
                [x, y, shift, WheelSpaceSwitch.pagingDelta(dx: CGFloat(x), dy: CGFloat(y), shift: shift).map(n) as Any? ?? NSNull()]
            },
            "turn": [(-1, 0, 3, false, true), (-1, 0, 3, false, false), (1, 0, 3, false, true), (1, 2, 3, false, true), (1, 1, 3, true, true), (-1, 1, 3, true, true)].map { step, index, count, inLibrary, allowed -> [Any] in
                let to: Any = switch WheelSpaceSwitch.target(step: step, index: index, count: count, inLibrary: inLibrary, libraryAllowed: allowed) {
                case .space(let i): i
                case .openLibrary: "open"
                case .closeLibrary: "close"
                case nil: NSNull()
                }
                return [step, index, count, inLibrary, allowed, to]
            },
        ]
        let json = String(decoding: try JSONSerialization.data(withJSONObject: samples, options: [.sortedKeys]), as: UTF8.self) + "\n"
        let root = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let file = root.appending(path: "desktop/ui/test/swipe-samples.json")
        if ProcessInfo.processInfo.environment["CRA_UPDATE_LOOK"] != nil { try json.write(to: file, atomically: true, encoding: .utf8) }
        #expect(try String(contentsOf: file, encoding: .utf8) == json)
    }
}
