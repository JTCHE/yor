#if canImport(CoreGraphics)
import CoreGraphics
#endif
import Foundation
import Testing
@testable import CraCore

@Suite("Picture in Picture on Windows and Linux")
struct DesktopPictureInPictureTests {
    typealias Screen = DesktopPictureInPicture.Screen
    let window = UUID(), other = UUID(), space = UUID(), away = UUID(), film = UUID(), mail = UUID()

    /// `film` on screen in the one window.
    func watching() -> DesktopPictureInPicture {
        var pip = DesktopPictureInPicture()
        #expect(pip.shows([window: Screen(space: space, tabs: [film])], alsoOnSpaceSwitch: false) { _, _ in true } == [])
        return pip
    }
    func show(_ pip: inout DesktopPictureInPicture, _ tab: UUID, in space: UUID? = nil, also: Bool = false, leaves: Bool = true) -> [DesktopPictureInPicture.Ask] {
        pip.shows([window: Screen(space: space ?? self.space, tabs: [tab])], alsoOnSpaceSwitch: also) { tab, _ in leaves && tab == film }
    }

    @Test("Leaving a tab asks its page, its video goes out, and coming back brings it home")
    func leaving() {
        var pip = watching()
        #expect(show(&pip, mail) == [.look(film, automatic: true)])
        #expect(show(&pip, mail) == [])
        #expect(pip.answered(film, "video", audible: true) == .request(film, automatic: true))
        #expect(pip.entered(film) == nil)
        #expect(pip.inside == film && pip.home(of: film) == space && pip.home(of: mail) == nil)
        #expect(show(&pip, film) == [.exit(film)])
        pip.left(film)
        #expect(pip.inside == nil && pip.home(of: film) == space)
        #expect(show(&pip, mail) == [.look(film, automatic: true)])
    }

    @Test("Not for a site or a setting that says no, nor for a tab that is gone")
    func refused() {
        var pip = watching()
        #expect(show(&pip, mail, leaves: false) == [])
        #expect(pip.answered(film, "video", audible: true) == nil)
    }

    @Test("Another space leaves the video in its page, as Arc, but for the setting", .bug("https://github.com/crabrowser/cra/issues/703"))
    func spaces() {
        var pip = watching()
        #expect(show(&pip, mail, in: away) == [])
        pip = watching()
        #expect(show(&pip, mail, in: away, also: true) == [.look(film, automatic: true)])
    }

    @Test("A tab another window still shows isn't left, nor one whose window closed")
    func windows() {
        var pip = DesktopPictureInPicture()
        let film = Screen(space: space, tabs: [film]), mail = Screen(space: space, tabs: [mail])
        _ = pip.shows([window: film, other: film], alsoOnSpaceSwitch: false) { _, _ in true }
        #expect(pip.shows([window: mail, other: film], alsoOnSpaceSwitch: false) { _, _ in true } == [])
        #expect(pip.shows([window: mail], alsoOnSpaceSwitch: false) { _, _ in true } == [])
    }

    @Test("A player in a frame: always for the command, on leaving only when it plays aloud")
    func frames() {
        var pip = watching()
        #expect(pip.toggle(film) == .look(film, automatic: false))
        #expect(pip.answered(film, "none", audible: false) == .frames(film, automatic: false))
        pip = watching()
        _ = show(&pip, mail)
        #expect(pip.answered(film, "none", audible: false) == nil)
        pip = watching()
        _ = show(&pip, mail)
        #expect(pip.answered(film, nil, audible: true) == .frames(film, automatic: true))
    }

    @Test("The command's own window stays when its tab is shown again, and the command closes it")
    func byHand() {
        var pip = watching()
        _ = pip.toggle(film)
        #expect(pip.entered(film) == nil)
        #expect(show(&pip, mail) == [])
        #expect(show(&pip, film) == [])
        #expect(pip.toggle(film) == .exit(film))
    }

    @Test("A page that answers once the user is back: its video stays home")
    func late() {
        var pip = watching()
        _ = show(&pip, mail)
        #expect(show(&pip, film) == [])
        #expect(pip.answered(film, "video", audible: true) == nil)
        pip = watching()
        _ = show(&pip, mail)
        _ = pip.answered(film, "video", audible: true)
        #expect(show(&pip, film) == [])
        #expect(pip.entered(film) == .exit(film))
        // Turned down, it is asked again the next time.
        pip = watching()
        _ = show(&pip, mail)
        _ = pip.answered(film, "video", audible: true)
        _ = show(&pip, film)
        #expect(show(&pip, mail) == [.look(film, automatic: true)])
    }

    @Test("A window covered by others is left as a tab is, and its video comes home with it")
    func covered() {
        var pip = watching(), told: [Bool] = []
        func cover(_ on: Bool) -> [DesktopPictureInPicture.Ask] {
            pip.shows([window: Screen(space: space, tabs: [film], covered: on)], alsoOnSpaceSwitch: false) { told.append($1); return $0 == film }
        }
        #expect(cover(true) == [.look(film, automatic: true)])
        #expect(told == [true] && !pip.isOnScreen(film))
        #expect(pip.answered(film, "video", audible: true) == .request(film, automatic: true))
        #expect(pip.entered(film) == nil)
        #expect(cover(false) == [.exit(film)])
        #expect(pip.isOnScreen(film))
    }

    @Test("A call's page opens its own window, closed as the call shows again")
    func calls() {
        var pip = watching()
        func show(_ tab: UUID) -> [DesktopPictureInPicture.Ask] {
            pip.shows([window: Screen(space: space, tabs: [tab])], alsoOnSpaceSwitch: false, isCall: { $0 == film }) { _, _ in true }
        }
        #expect(show(mail) == [.call(film)])
        #expect(pip.answered(film, "asked", audible: true) == nil)
        #expect(show(film) == [.callShown(film), .look(mail, automatic: true)])
        // One that has no such window is asked for its video.
        pip = watching()
        #expect(show(mail) == [.call(film)])
        #expect(pip.answered(film, "uncalled", audible: true) == .look(film, automatic: true))
        #expect(pip.answered(film, "video", audible: true) == .request(film, automatic: true))
    }

    @Test("A call left as a video comes home waits for its window to close (#1044)")
    func callWaits() {
        var pip = watching()
        func show(_ tab: UUID) -> [DesktopPictureInPicture.Ask] {
            pip.shows([window: Screen(space: space, tabs: [tab])], alsoOnSpaceSwitch: false, isCall: { $0 == mail }) { _, _ in true }
        }
        #expect(show(mail) == [.look(film, automatic: true)])
        #expect(pip.answered(film, "video", audible: true) == .request(film, automatic: true))
        #expect(pip.entered(film) == nil)
        #expect(show(film) == [.exit(film), .later])
        #expect(pip.left(film) == [.call(mail)])
        #expect(pip.waited() == [])
    }

    @Test("A page that is gone takes its window along")
    func gone() {
        var pip = watching()
        _ = pip.toggle(film)
        _ = pip.entered(film)
        pip.gone(film)
        #expect(pip.inside == nil)
    }

    /// The engine draws the window: its copy of the layout (picture_layout.h) is held to these, y going down.
    @Test func theEngineLaysTheWindowOutAsCraCore() throws {
        func box(_ r: CGRect, in height: CGFloat? = nil) -> String { "{\(r.minX), \(height.map { $0 - r.maxY } ?? r.minY), \(r.width), \(r.height)}" }
        var text = "// Written from CraCore's PictureInPictureLayout and PictureInPictureScrubber. Don't edit.\n"
        for size in [CGSize(width: 224, height: 126), CGSize(width: 279, height: 157), CGSize(width: 280, height: 158), CGSize(width: 399, height: 224),
                     CGSize(width: 400, height: 225), CGSize(width: 801, height: 451), CGSize(width: 224, height: 398), CGSize(width: 900, height: 300)] {
            let centre = PictureInPictureLayout.centreControls(width: min(size.width, size.height * 16 / 9))
            let back: CGFloat = PictureInPictureLayout.labelsBackToTab(width: size.width) ? 110 : 26
            let bar = PictureInPictureLayout.topBar(width: size.width, buttonSize: 26, backWidth: back, addressWidth: 90)
            text += "LAYOUT(\(size.width), \(size.height), \(back), "
                + "(PictureCentre{\(centre.playPointSize), \(centre.playDiameter), \(centre.skipPointSize), \(centre.skipDiameter), \(centre.gap), \(centre.showsSkips)}), "
                + "(Box\(box(bar.back))), (Box\(box(bar.minimize))), (Box\(box(bar.close))), (Box\(box(bar.address ?? .zero))), "
                + "(Box\(box(PictureInPictureScrubber.track(in: size), in: size.height))), (Box\(box(PictureInPictureScrubber.dragArea(in: size), in: size.height))))\n"
        }
        for size in [CGSize(width: 224, height: 126), CGSize(width: 440, height: 248), CGSize(width: 900, height: 506), CGSize(width: 224, height: 398)] {
            text += "CAPTION(\(size.width), \(size.height), \(PictureInPictureCaptions.fontSize(width: size.width)), "
                + "\(PictureInPictureCaptions.bottom(in: size, controlsShown: false)), \(PictureInPictureCaptions.bottom(in: size, controlsShown: true)))\n"
        }
        text += "CAPTIONBOX(\(PictureInPictureCaptions.boxAlpha), \(PictureInPictureCaptions.boxRadius))\n"
        for up in [-50.0, 0, 29, 31, 95, 200, 900] { text += "RATE(\(up), \(PictureInPictureScrubber.rate(above: up)))\n" }
        let screen = CGRect(x: 0, y: 0, width: 1728, height: 1117), free = CGRect(x: 0, y: 40, width: 1728, height: 1044)
        for aspect in [16.0 / 9, 1, 9.0 / 16, 21.0 / 9] {
            for left in [CGRect?.none, CGRect(x: 100, y: 300, width: 500, height: 281), CGRect(x: 5000, y: 0, width: 400, height: 225), CGRect(x: 10, y: 100, width: 9000, height: 500)] {
                let frame = PictureInPictureLayout.initialFrame(aspect: aspect, screen: screen, visible: free, remembered: left)
                text += "FRAME(\(aspect), (Box\(box(free, in: screen.height))), (\(left.map { "Box" + box($0, in: screen.height) } ?? "std::nullopt")), (Box\(box(frame, in: screen.height))))\n"
            }
        }
        // Two fingers: thrown, let go, and pinched (picture_throw.h).
        let up = { (r: CGRect) in box(r, in: screen.height) }, held = CGRect(x: 700, y: 400, width: 400, height: 225)
        for speed in [CGVector(dx: 1200, dy: 0), CGVector(dx: -1200, dy: 300), CGVector(dx: -900, dy: -900), CGVector(dx: 100, dy: 1500), .zero] {
            let to = PictureInPictureThrow.frame(in: PictureInPictureThrow.corner(for: held, velocity: speed, in: free), size: held.size, visible: free, margin: PictureInPictureLayout.edgeMargin)
            text += "THROWN((Box\(up(held))), (Speed{\(speed.dx), \(-speed.dy)}), (Box\(up(free))), (Box\(up(to))))\n"
        }
        for frame in [held, CGRect(x: -50, y: 1000, width: 400, height: 225), CGRect(x: 1500, y: 0, width: 400, height: 225)] {
            text += "REST((Box\(up(frame))), (Box\(up(free))), (Box\(up(PictureInPictureThrow.rest(frame, size: frame.size, visible: free, margin: 10)))))\n"
        }
        for moves in [[30.0, 30, 30], [2, 2, 2], [40, 1, 0], [12, 12, 12]] {
            var fingers = PictureInPictureThrow(frame: held, at: 0)
            for (i, dx) in moves.enumerated() { _ = fingers.move(dx: dx, dy: 0, at: Double(i + 1) * 0.01) }
            text += "RELEASE((std::array<double, 3>{\(moves[0]), \(moves[1]), \(moves[2])}), \(fingers.releaseVelocity(at: 0.03)?.dx ?? 0))\n"
        }
        var flight = PictureInPictureFlight(from: CGPoint(x: 100, y: 100), velocity: CGVector(dx: 1500, dy: 0), to: CGPoint(x: 900, y: 400))
        for n in 1...3 { let at = flight.step(0.05); text += "FLIGHT(\(n), \(at.x), \(at.y))\n" }
        for (frame, anchor) in [(held, CGPoint(x: 0.5, y: 0.5)), (held, CGPoint(x: 0.1, y: 0.8)), (CGRect(x: 1318, y: 849, width: 400, height: 225), CGPoint(x: 0.5, y: 0.5)), (CGRect(x: 20, y: 60, width: 400, height: 225), CGPoint(x: 0.9, y: 0.2))] {
            for by in [0.1, 0.6, 5, -0.2, -0.9] {
                let limits = PictureInPictureLayout.sizeLimits(aspect: 16.0 / 9, screen: screen, visible: free)
                var pinch = PictureInPicturePinch(frame: frame, anchor: anchor, tracksElasticEdges: true)
                _ = pinch.magnify(by: by, minSize: limits.min, maxSize: limits.max, visible: free)
                let to = pinch.frame(atWidth: frame.width * pinch.scale, minSize: limits.min, maxSize: limits.max, visible: free)
                text += "PINCH((Box\(up(frame))), \(anchor.x), \(1 - anchor.y), \(by), \(limits.min.width), \(limits.min.height), \(limits.max.width), \(limits.max.height), (Box\(up(free))), (Box\(up(to))))\n"
            }
        }
        // Tucked away past the screen's edge (picture_tuck.h), with another screen to the left of the second one.
        let main = PictureInPictureLayout.Display(id: "1", frame: screen, visible: CGRect(x: 0, y: 40, width: 1660, height: 1044))
        let beside = PictureInPictureLayout.Display(id: "2", frame: CGRect(x: -1200, y: 0, width: 1200, height: 1117), visible: CGRect(x: -1200, y: 0, width: 1200, height: 1117))
        func tuck(_ t: PictureInPictureTuck?) -> String { t.map { "(PictureTuck{\($0.side == .right), Box\(up($0.frame)), Box\(up($0.home))})" } ?? "std::nullopt" }
        func spot(_ p: CGPoint) -> String { "(Spot{\(p.x), \(screen.height - p.y)})" }
        let sets: [[PictureInPictureLayout.Display]] = [[main], [main, beside]], lefts: [CGFloat] = [1428, 1528, 1329, -200, -100, 700]
        for (n, displays) in zip([1, 2], sets) {
            for x in lefts {
                let letGo = CGRect(x: x, y: 20, width: 400, height: 225)
                for pointer in [CGPoint(x: x + 30, y: 100), CGPoint(x: 1727, y: 100), CGPoint(x: 1, y: 100)] {
                    text += "TUCK(\(n), (Box\(up(letGo))), (Box\(up(held))), \(spot(pointer)), \(tuck(.init(dropping: letGo, start: held, pointer: pointer, displays: displays))))\n"
                }
                let by = CGPoint(x: x + 30, y: 100)
                let lifts: [(CGVector?, CGPoint)] = [(nil, CGPoint(x: 1659, y: 100)), (CGVector(dx: 1200, dy: 0), by), (CGVector(dx: -1200, dy: 0), by), (CGVector(dx: 300, dy: 1200), by)]
                for (velocity, pointer) in lifts {
                    var swipe = PictureInPictureThrow(frame: held, at: 0, pointer: CGVector(dx: pointer.x - letGo.minX, dy: pointer.y - letGo.minY))
                    _ = swipe.move(dx: letGo.minX - held.minX, dy: letGo.minY - held.minY, at: 0.01)
                    let speed = velocity.map { "(Speed{\($0.dx), \(-$0.dy)})" } ?? "std::nullopt"
                    text += "LIFTED(\(n), (Box\(up(letGo))), (Box\(up(held))), \(spot(pointer)), \(speed), \(tuck(.init(lifting: swipe, velocity: velocity, displays: displays))))\n"
                }
            }
        }
        let away = try #require(PictureInPictureTuck(dropping: CGRect(x: 1500, y: 300, width: 400, height: 225), start: held, pointer: nil, displays: [main]))
        for x in [1636.0, 1620, 1600, 1300, 900, -200] {
            let at = CGRect(x: x, y: 500, width: 400, height: 225)
            let end = switch away.dropped(at: at, pointer: nil, displays: [main]) {
            case .tucked(let t): "PictureTuck::End::kTucked, \(tuck(t))"
            case .back(let home): "PictureTuck::End::kBack, (PictureTuck{true, Box\(up(away.frame)), Box\(up(home))})"
            case .free: "PictureTuck::End::kFree, \(tuck(away))"
            }
            text += "PULLED(\(tuck(away)), (Box\(up(at))), \(end))\n"
        }
        let file = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().appending(path: "desktop/tests/picture_samples.inc")
        if ProcessInfo.processInfo.environment["CRA_UPDATE_LOOK"] != nil { try text.write(to: file, atomically: true, encoding: .utf8) }
        #expect(try String(contentsOf: file, encoding: .utf8) == text)
    }
}
