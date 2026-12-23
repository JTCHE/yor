import Foundation
import Testing
@testable import CraCore
#if canImport(CoreGraphics)
import CoreGraphics
#endif

/// The Peeks of a Windows or Linux window (DesktopPeek.swift).
@Suite struct DesktopPeekTests {
    private let a = UUID(), b = UUID(), link = CGRect(x: 10, y: 20, width: 30, height: 12)
    private let page = CGRect(x: 0, y: 0, width: 100, height: 200)

    /// What the page's script says of a link there.
    private func says(_ r: CGRect) -> String {
        #"{"x":\#(r.minX / 100),"y":\#(r.minY / 200),"width":\#(r.width / 100),"height":\#(r.height / 200)}"#
    }

    private func rounded(_ r: CGRect) -> CGRect { CGRect(x: r.minX.rounded(), y: r.minY.rounded(), width: r.width.rounded(), height: r.height.rounded()) }

    private func shown(_ peeks: inout DesktopPeeks, from tab: UUID, link: CGRect? = nil, clicked: CGPoint? = nil) -> UUID {
        let id = peeks.open("https://other.example/", from: tab).id
        _ = peeks.looks(id, in: page, pointer: clicked ?? .init(x: 50, y: 50), age: clicked == nil ? 9 : 0.1)
        peeks.found(id, link.map(says) ?? "null")
        peeks.landed(id)
        return id
    }

    @Test func itOpensOutOfItsLinkAndLands() {
        var peeks = DesktopPeeks()
        let id = peeks.open("https://other.example/", from: a).id
        #expect(peeks.shown(over: [a])?.phase == .finding && peeks.shown(over: [b]) == nil)
        peeks.landed(id)
        #expect(peeks[id]?.phase == .finding)
        #expect(peeks.looks(id, in: page, pointer: .init(x: 25, y: 50), age: 0.1)?.contains("const px = 0.25 * vv.width + vv.offsetLeft, py = 0.25 *") == true)
        peeks.found(id, says(link))
        #expect(peeks[id]?.phase == .opening && peeks[id]?.origin.map(rounded) == link && peeks[id]?.fromLink == true)
        peeks.found(id, "null")
        #expect(peeks[id]?.origin == link)
        peeks.landed(id)
        #expect(peeks[id]?.phase == .shown)
    }

    @Test func eachTabHasOneAndItWaitsForIt() {
        var peeks = DesktopPeeks()
        let first = shown(&peeks, from: a), other = peeks.open("https://b.example/", from: b).id
        #expect(peeks.shown(over: [a])?.id == first)
        peeks.settle(onScreen: [a]) { _ in true }
        #expect(peeks[other]?.phase == .shown, "off screen it lands unseen")
        #expect(peeks.shown(over: [b])?.id == other)
        let next = peeks.open("https://c.example/", from: a).id
        #expect(peeks[first] == nil && peeks.all.count == 2)
        peeks.settle(onScreen: [b]) { $0 == b }
        #expect(peeks[next] == nil && peeks.all.map(\.id) == [other])
        peeks.drop(from: b)
        #expect(peeks.all.isEmpty)
    }

    @Test func withNoLinkItGrowsFromTheClickOrTheWholeArea() {
        for (pointer, age, answer, origin) in [(CGPoint(x: 50, y: 60), 0.1, nil, CGRect(x: 40, y: 50, width: 20, height: 20)), (.init(x: 5, y: 199), 0.1, "null", .init(x: 0, y: 180, width: 20, height: 20)),
                                               (.init(x: 50, y: 60), 2, "null", nil), (.init(x: 150, y: 60), 0.1, "nonsense", nil)] as [(CGPoint, Double, String?, CGRect?)] {
            var peeks = DesktopPeeks()
            let id = peeks.open("https://other.example/", from: a).id
            #expect(peeks.looks(id, in: page, pointer: pointer, age: age) != nil)
            peeks.found(id, answer)
            #expect(peeks[id]?.phase == .opening && peeks[id]?.origin == origin && peeks[id]?.fromLink == false)
        }
        var peeks = DesktopPeeks()
        let back = peeks.open("https://other.example/", from: a, reopened: true).id
        #expect(peeks.looks(back, in: page, pointer: .init(x: 50, y: 60), age: 9) == nil)
        #expect(peeks[back]?.origin == CGRect(x: 40, y: 50, width: 20, height: 20), "brought back, from the pointer")
        let nowhere = peeks.open("https://other.example/", from: b).id
        #expect(peeks.looks(nowhere, in: .zero, pointer: .zero, age: 0) == nil && peeks[nowhere]?.phase == .opening && peeks[nowhere]?.origin == nil)
    }

    @Test func itClosesIntoItsLinkWhereThatIsNow() {
        let moved = CGRect(x: 10, y: 120, width: 30, height: 12)
        for (answer, from, target) in [(says(moved), true, moved), (nil, true, link), ("null", true, nil), ("null", false, CGRect(x: 40, y: 50, width: 20, height: 20))] as [(String?, Bool, CGRect?)] {
            var peeks = DesktopPeeks()
            let id = shown(&peeks, from: a, link: from ? link : nil, clicked: from ? nil : .init(x: 50, y: 60))
            #expect(peeks.close(id, by: .closeButton) == .asks)
            #expect(peeks.close(id, by: .closeButton) == .nothing)
            #expect(peeks.again(id).contains("const px = \(from ? 0.25 : 0.5)") )
            peeks.leaves(id, answer, page: page)
            #expect(peeks[id]?.phase == .leaving && peeks[id]?.target.map(rounded) == target)
            peeks.settle(onScreen: [b]) { _ in true }
            #expect(peeks.all.isEmpty, "a tab switch ends a close")
        }
        var peeks = DesktopPeeks()
        let id = shown(&peeks, from: a)
        _ = peeks.close(id, by: .background)
        peeks.leaves(id, "null", page: page)
        #expect(peeks[id]?.phase == .leaving && peeks[id]?.target == nil)
        let unseen = peeks.open("https://d.example/", from: b).id
        #expect(peeks.close(unseen, by: .closeShortcut) == .drops && peeks[unseen] == nil)
    }

    @Test func aCallAndAKeptEscapeAskFirst() {
        var peeks = DesktopPeeks()
        let id = shown(&peeks, from: a)
        peeks[id]?.capturing = true
        #expect(peeks.close(id, by: .background) == .holds(10) && peeks[id]?.hold == .mediaInput)
        peeks.holdEnds(id, 7)
        #expect(peeks[id]?.hold == .mediaInput)
        peeks.holdEnds(id, 1)
        #expect(peeks[id]?.hold == nil)
        peeks[id]?.capturing = false
        #expect(peeks.close(id, by: .escape(prefersConfirmation: true)) == .holds(1))
        #expect(peeks.close(id, by: .escape(prefersConfirmation: false)) == .asks)
    }

    @Test func whichClicksPeek() {
        let settings = AppSettings()
        func opens(_ url: String = "https://other.example/", shift: Bool = false, newTab: Bool = false, held: Int = 0, age: Double = 0.1, pinned: Bool = true) -> Bool {
            DesktopPeeks.opens(url, from: "https://site.example/", shiftClick: shift, newTab: newTab, held: held, age: age, fromPinned: pinned, settings: settings)
        }
        #expect(opens() && !opens(pinned: false) && opens(shift: true, held: 4, pinned: false))
        #expect(!opens("https://site.example/b") && opens("https://site.example/b", newTab: true))
        #expect(!opens(newTab: true, held: 5), "Ctrl+Shift-click asks for a tab")
        #expect(opens(newTab: true, held: 5, age: -1))
    }

    @Test func theCardsBar() {
        let bar = DesktopPaneBar(peek: "https://www.other.example/page", human: "other.example/page", back: true, forward: false, loading: false, colour: nil)
        #expect(bar.left.map(\.kind) == ["back", "forward", "reload"] && bar.left.map(\.enabled) == [true, false, true] && bar.right.isEmpty)
        #expect(bar.host == "other.example" && bar.path == "/page" && bar.fill == "#FFFFFF" && bar.ink == "rgb(0 0 0 / 0.8)" && bar.rule == nil)
        // On a light bar white didn't show (#694).
        #expect(bar.hover == "rgb(0 0 0 / 0.05)" && bar.addressHover == "rgb(0 0 0 / 0.05)")
        let dark = DesktopPaneBar(peek: "https://other.example/", human: "other.example", back: true, forward: false, loading: false, colour: "#101010")
        #expect(dark.hover == "rgb(255 255 255 / 0.1)" && dark.addressHover == "rgb(255 255 255 / 0.08)")
    }

    @Test func peekInEveryTabIsListedWhileItDoesSomething() {
        var settings = AppSettings()
        func listed() -> Bool { DesktopSettings.sections(.views, settings).flatMap(\.rows).contains { $0.id == "peekInEveryTab" } }
        #expect(listed())
        settings.peekLinksToOtherSites = false
        #expect(!listed())
    }

    @Test func theInterfaceDrawsCraCoresPeek() throws {
        let root = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        for (path, json) in [("desktop/ui/src/peek.json", DesktopPeeks.json), ("desktop/ui/test/peek-samples.json", DesktopPeeks.samples)] {
            let file = root.appending(path: path)
            if ProcessInfo.processInfo.environment["CRA_UPDATE_LOOK"] != nil { try json.write(to: file, atomically: true, encoding: .utf8) }
            #expect(try String(contentsOf: file, encoding: .utf8) == json)
        }
    }

    /// Cancel in "Leave site?" (GitHub #944): it grows back out of the pointer.
    @Test func itsPageIsAskedOnceItIsGoneAndBringsItBack() {
        var peeks = DesktopPeeks()
        let id = shown(&peeks, from: a, link: link)
        #expect(!peeks.gone(id) && peeks.close(id, by: .closeButton) == .asks)
        peeks.leaves(id, says(link), page: page)
        #expect(peeks.gone(id) && !peeks.gone(id))
        #expect(peeks.shown(over: [a]) == nil && peeks[id] != nil, "out of sight, its page kept")
        #expect(peeks.close(id, by: .closeShortcut) == .nothing)
        peeks.settle(onScreen: [a]) { _ in true }
        #expect(peeks[id]?.phase == .away)
        peeks.comesBack(id)
        #expect(peeks.shown(over: [a])?.phase == .finding && peeks[id]?.target == nil)
        #expect(peeks.looks(id, in: page, pointer: .init(x: 60, y: 70), age: 9) == nil)
        #expect(peeks[id]?.phase == .opening && peeks[id]?.origin == CGRect(x: 58, y: 68, width: 4, height: 4) && peeks[id]?.fromLink == false)
        peeks.landed(id)
        #expect(peeks.close(id, by: .closeButton) == .asks, "and closes again")
    }
}
