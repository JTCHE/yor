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
        #expect(pip.shows([window: Screen(space: space, tabs: [film])], alsoOnSpaceSwitch: false) { _ in true } == [])
        return pip
    }
    func show(_ pip: inout DesktopPictureInPicture, _ tab: UUID, in space: UUID? = nil, also: Bool = false, leaves: Bool = true) -> [DesktopPictureInPicture.Ask] {
        pip.shows([window: Screen(space: space ?? self.space, tabs: [tab])], alsoOnSpaceSwitch: also) { leaves && $0 == film }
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
        _ = pip.shows([window: film, other: film], alsoOnSpaceSwitch: false) { _ in true }
        #expect(pip.shows([window: mail, other: film], alsoOnSpaceSwitch: false) { _ in true } == [])
        #expect(pip.shows([window: mail], alsoOnSpaceSwitch: false) { _ in true } == [])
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
        for up in [-50.0, 0, 29, 31, 95, 200, 900] { text += "RATE(\(up), \(PictureInPictureScrubber.rate(above: up)))\n" }
        let screen = CGRect(x: 0, y: 0, width: 1728, height: 1117), free = CGRect(x: 0, y: 40, width: 1728, height: 1044)
        for aspect in [16.0 / 9, 1, 9.0 / 16, 21.0 / 9] {
            for left in [CGRect?.none, CGRect(x: 100, y: 300, width: 500, height: 281), CGRect(x: 5000, y: 0, width: 400, height: 225), CGRect(x: 10, y: 100, width: 9000, height: 500)] {
                let frame = PictureInPictureLayout.initialFrame(aspect: aspect, screen: screen, visible: free, remembered: left)
                text += "FRAME(\(aspect), (Box\(box(free, in: screen.height))), (\(left.map { "Box" + box($0, in: screen.height) } ?? "std::nullopt")), (Box\(box(frame, in: screen.height))))\n"
            }
        }
        let file = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().appending(path: "desktop/tests/picture_samples.inc")
        if ProcessInfo.processInfo.environment["CRA_UPDATE_LOOK"] != nil { try text.write(to: file, atomically: true, encoding: .utf8) }
        #expect(try String(contentsOf: file, encoding: .utf8) == text)
    }
}
