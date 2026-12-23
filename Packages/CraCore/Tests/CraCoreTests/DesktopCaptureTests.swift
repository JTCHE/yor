@testable import CraCore
import Foundation
import Testing

@Suite struct DesktopCaptureTests {
    private let page = UUID()
    private func answer(_ tag: String, _ x: Int, _ y: Int, _ w: Int, _ h: Int) -> String {
        #"{"view":{"w":1000,"h":800},"stack":[{"tag":"\#(tag)","inline":false,"shadow":false,"w":\#(w),"h":\#(h),"x":\#(x),"y":\#(y),"width":\#(w),"height":\#(h)}]}"#
    }
    private func shown() -> DesktopCapture {
        var c = DesktopCapture(page: page, turn: 1)
        _ = c.takes(2)
        _ = c.came(2, taken: true, size: CGSize(width: 1000, height: 800))
        return c
    }

    @Test func onePictureIsTakenAtATime() {
        var c = DesktopCapture(page: page, turn: 1)
        #expect(c.takes(2) && !c.takes(3))
        #expect(c.came(9, taken: true, size: CGSize(width: 10, height: 10)) == .ignored)
        #expect(c.came(2, taken: true, size: CGSize(width: 1000, height: 800)) == .shown(drops: nil, again: true) && c.shot == 2)
        #expect(c.takes(4) && c.came(4, taken: true, size: CGSize(width: 1000, height: 800)) == .shown(drops: 2, again: false))
        // One that fails later leaves the last on show; the first ends the mode.
        #expect(c.takes(5) && c.came(5, taken: false, size: .zero) == .shown(drops: nil, again: false) && c.shot == 4)
        var first = DesktopCapture(page: page, turn: 1)
        #expect(first.takes(2) && first.came(2, taken: false, size: .zero) == .failed)
    }

    @Test func theLatestPointWaitsForThePagesAnswer() {
        var c = shown()
        #expect(c.points(at: CGPoint(x: 50, y: 50), deeper: false) == CGPoint(x: 50, y: 50))
        #expect(c.points(at: CGPoint(x: 60, y: 60), deeper: false) == nil && c.points(at: CGPoint(x: 70, y: 70), deeper: false) == nil)
        #expect(c.answered(answer("IMG", 40, 40, 200, 150)) == CGPoint(x: 70, y: 70))
        #expect(c.element == CGRect(x: 40, y: 40, width: 200, height: 150))
        #expect(c.answered("") == nil && c.element == nil)
        _ = c.points(at: CGPoint(x: 80, y: 80), deeper: false)
        // The pointer left before the answer.
        #expect(c.points(at: nil, deeper: false) == nil && c.answered(answer("IMG", 40, 40, 200, 150)) == nil && c.element == nil)
    }

    @Test func anAnswerAboutWhereThePointerWasIsLeft() {
        var c = shown()
        _ = c.points(at: CGPoint(x: 50, y: 50), deeper: false)
        _ = c.points(at: CGPoint(x: 900, y: 700), deeper: false)
        #expect(c.answered(answer("IMG", 40, 40, 200, 150)) == CGPoint(x: 900, y: 700) && c.element == nil)
    }

    @Test func altTakesTheElementRightUnderThePointer() {
        var c = shown()
        _ = c.points(at: CGPoint(x: 50, y: 50), deeper: false)
        // A small one, which Arc's choice leaves.
        _ = c.answered(answer("SPAN", 45, 45, 30, 20))
        #expect(c.element == nil)
        #expect(c.points(at: CGPoint(x: 50, y: 50), deeper: true) == nil && c.element == CGRect(x: 45, y: 45, width: 30, height: 20))
    }

    @Test func theMenuHasWhatThereIsHere() {
        let a = CaptureMenuLayout.Destination(id: UUID(), title: "Trip"), b = CaptureMenuLayout.Destination(id: UUID(), title: "")
        #expect(DesktopCapture.rows(easels: [a, b]).map { $0.map(\.item) } == [[.library, .copy, .save], [.edit, .retake], [.newEasel, .easel(a.id), .easel(b.id)]])
        #expect(DesktopCapture.rows(easels: [a, b])[2].map(\.title) == ["New Easel", "Trip", "Untitled Easel"])
        // As the Mac's, without Messages, whose room an easel takes.
        #expect(DesktopCapture.shown(easels: [a, b], filter: "", maxHeight: 2000) == DesktopCapture.rows(easels: [a, b]))
        #expect(DesktopCapture.shown(easels: [a, b], filter: "message", maxHeight: 2000).isEmpty)
    }

    /// MainWindowController.captureSource and EaselFiles.captureItem.
    @Test func aCaptureGoesOnAnEaselWithWhereItCameFrom() throws {
        let rect = CGRect(x: 200, y: 100, width: 1600, height: 400), size = CGSize(width: 2000, height: 1200)
        let live = try #require(DesktopCapture.source(url: "https://a.example/x", title: "A", answer: "[0, 250.5, 1000, 600]", rect: rect, of: size))
        #expect(live.canGoLive && live.scroll == .init(0, 250.5) && live.viewport == .init(1000, 600) && live.area == .init(x: 100, y: 50, width: 800, height: 200) && live.title == "A")
        // A page that doesn't answer keeps its address, and stays a picture.
        for answer in ["", "null", "[1,2,3]", "[0,0,0,0]"] {
            let plain = try #require(DesktopCapture.source(url: "https://a.example/x", title: "", answer: answer, rect: rect, of: size))
            #expect(!plain.canGoLive && plain.url == "https://a.example/x" && plain.title == nil)
        }
        #expect(DesktopCapture.source(url: "chrome://settings", title: "S", answer: "[0,0,10,10]", rect: rect, of: size) == nil)
        let card = DesktopCapture.item("p.png", width: 1600, height: 400, source: live, on: nil)
        #expect(card.frame == .init(x: 120, y: 160, width: 640, height: 160))
        guard case .capture(let kept) = card.kind else { Issue.record("not a capture"); return }
        #expect(kept.image == "p.png" && kept.area == live.area)
        let below = DesktopCapture.item("q.png", width: 300, height: 90, source: nil, on: Easel(title: "T", items: [card]))
        #expect(below.kind == .image(file: "q.png") && below.frame == .init(x: 120, y: 360, width: 300, height: 90))
        #expect(DesktopCapture.item("q.png", width: 300, height: 90, source: nil, on: Easel()).frame.y == 200)
    }

    @Test func aCaptureIsNamedAsOnTheMac() {
        #expect(DesktopCapture.fileName(Date(timeIntervalSince1970: 0), in: TimeZone(secondsFromGMT: 0)!) == "Yor Capture 1970-01-01 at 00.00.00.png")
    }

    /// Save to Library's row says it is there, and no capture goes over another (#2154).
    @Test(.bug("https://github.com/crabrowser/cra/issues/2154"))
    func oneKeptInTheLibrarySaysSo() {
        #expect(DesktopCapture.rows()[0].map(\.title) == ["Save to Library", "Copy", "Save..."])
        #expect(DesktopCapture.rows(inLibrary: true)[0].map(\.title) == ["Saved to Library", "Copy", "Save..."])
        #expect(DesktopCapture.free("Yor Capture.png") { _ in false } == "Yor Capture.png")
        #expect(DesktopCapture.free("Yor Capture.png") { ["Yor Capture.png", "Yor Capture 2.png"].contains($0) } == "Yor Capture 3.png")
    }

    @Test func aSharedPageGoesInAMessageWhole() {
        #expect(PageShare.mail(title: "Fish & chips?", url: "https://a.example/?q=1&b=2#c") == "mailto:?subject=Fish%20%26%20chips%3F&body=https%3A%2F%2Fa.example%2F%3Fq%3D1%26b%3D2%23c")
    }

    @Test func thePortraitsColoursFollowTheChoices() {
        var p = DesktopPortrait(page: page, turn: 1, choices: .init(background: .wallpaper), site: "#1F6FEB")
        #expect(p.look.website && p.look.site == "rgb(31 111 235)" && p.look.mark)
        let site = p.look.leading
        #expect(p.pick("color", x: 0) && !p.look.website && p.look.leading != site && p.look.light)
        #expect(p.pick("color", x: 7) && p.look.position == 1)
        #expect(p.pick("watermark", x: nil) && !p.look.mark && p.pick("website", x: nil) && p.look.leading == site)
        #expect(!p.pick("wallpaper", x: nil) && !p.pick("color", x: nil))
    }

    @Test func theInterfaceDrawsCraCoresCapture() throws {
        let root = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        for (path, json) in [("desktop/ui/src/capture.json", DesktopCapture.json), ("desktop/ui/test/capture-samples.json", DesktopCapture.samples)] {
            let file = root.appending(path: path)
            if ProcessInfo.processInfo.environment["CRA_UPDATE_LOOK"] != nil { try json.write(to: file, atomically: true, encoding: .utf8) }
            #expect(try String(contentsOf: file, encoding: .utf8) == json)
        }
    }
}
