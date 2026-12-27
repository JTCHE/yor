import Foundation
import Testing
@testable import CraCore

/// Where a row let go in the sidebar of the Windows and Linux app lands (DesktopDrag.swift).
@Suite struct DesktopDragTests {
    private typealias D = DesktopDrag

    private func place(_ c: D.Carried, _ r: D.Row, _ share: Double, rested: Bool = false, cards: Bool = false) -> D.Place? {
        D.landing(c, over: r, share: share, rested: rested, cards: cards).place
    }

    @Test func aRowsQuartersPutItBesideAndItsMiddleMakesASplitAfterARest() {
        #expect(place(.init(.tabs), .init(.tab), 0.1) == .before && place(.init(.tabs), .init(.tab), 0.9) == .after)
        // The halves until it has rested (#942).
        #expect(D.landing(.init(.tabs), over: .init(.tab), share: 0.4) == .init(place: .before, holds: true))
        #expect(D.landing(.init(.tabs), over: .init(.tab), share: 0.6) == .init(place: .after, holds: true))
        #expect(place(.init(.tabs), .init(.tab), 0.6, rested: true) == .split)
        #expect(D.landing(.init(.tabs), over: .init(.tab), share: 0.75, rested: true) == .init(place: .after, holds: false))
    }

    @Test func picksGoInASplitTogetherOrNotAtAll() {
        #expect(place(.init(.tabs, count: 3), .init(.tab), 0.5, rested: true) == .split)
        #expect(place(.init(.tabs, count: 4), .init(.tab), 0.5, rested: true) == .after)
        #expect(place(.init(.rows, count: 2), .init(.tab), 0.5, rested: true) == .after, "a folder is among them (#1972)")
        #expect(place(.init(.tabs), .init(.split, panes: 2), 0.5) == .into && place(.init(.tabs), .init(.split, panes: 4), 0.5) == nil)
    }

    /// SidebarSpring, on what is known where the interface decides.
    @Test func aRestOpensAClosedFolderItGoesIntoAndALinkAlsoATab() {
        let opens = { (c: D.Carried, r: D.Row, share: Double) in D.landing(c, over: r, share: share).opens }
        #expect(opens(.init(.tabs), .init(.folder), 0.5) && !opens(.init(.tabs), .init(.folder), 0.1) && !opens(.init(.tabs), .init(.folder, open: true), 0.5))
        #expect(!opens(.init(.tabs), .init(.folder, live: true), 0.5) && opens(.init(.link), .init(.folder, live: true), 0.5), "a link may be on its way to a page in it")
        #expect(!opens(.init(.tabs), .init(.tab), 0.5) && opens(.init(.link), .init(.tab), 0.5) && !opens(.init(.link), .init(.tab, shown: true), 0.5))
        #expect(!opens(.init(.rows), .init(.folder, own: true), 0.5))
    }

    @Test func aFolderTakesItAndAnOpenOnesTopIsUnderItsName() {
        #expect(place(.init(.tabs), .init(.folder), 0.5) == .into && place(.init(.link), .init(.folder), 0.5) == .into)
        #expect(place(.init(.tabs), .init(.folder), 0.9) == .after && place(.init(.tabs), .init(.folder, open: true), 0.9) == .top)
        #expect(place(.init(.tabs), .init(.folder, open: true, live: true), 0.5) == nil)
        #expect(place(.init(.rows, folder: true), .init(.folder, open: true, tidy: true), 0.5, cards: true) == nil)
        #expect(place(.init(.rows, folder: true, tidy: true), .init(.folder), 0.5, cards: true) == nil)
    }

    @Test func nothingShowsWhereNothingWouldChange() {
        for (at, share) in [(2, 0.1), (3, 0.1), (3, 0.9), (4, 0.9)] { #expect(place(.init(.tabs, at: at), .init(.tab, index: 3), share) == nil, "\(at)") }
        #expect(place(.init(.tabs), .init(.folder, open: true, first: true), 0.9) == nil && place(.init(.tabs, count: 2), .init(.folder, open: true, first: true), 0.9) == .top)
        #expect(place(.init(.tabs, at: 4), .init(.tab, index: 3), 0.1) == .before && place(.init(.tabs, count: 2, at: 2), .init(.tab, index: 3), 0.1) == .before)
        #expect(place(.init(.tabs), .init(.tab, own: true), 0.5, rested: true) == nil)
        #expect(place(.init(.link), .init(.tab), 0.5) == nil && place(.init(.link), .init(.tab), 0.1) == .before)
        #expect(place(.init(.tabs), .init(.tab, live: true), 0.1) == nil && place(.init(.tabs, at: 0), .init(.tab, live: true), 0.1) == .before)
    }

    /// CRA_UPDATE_LOOK=1 writes them.
    @Test func theInterfaceHasCraCoresNumbersAndDecisions() throws {
        let root = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        func check(_ path: String, _ text: String) throws {
            let file = root.appending(path: path)
            if ProcessInfo.processInfo.environment["CRA_UPDATE_LOOK"] != nil { try text.write(to: file, atomically: true, encoding: .utf8) }
            #expect(try String(contentsOf: file, encoding: .utf8) == text, "\(path)")
        }
        for (path, value) in [("desktop/ui/src/drag.json", D.numbers), ("desktop/ui/test/drag-samples.json", D.samples), ("desktop/ui/test/gap-samples.json", D.gaps)] {
            try check(path, String(decoding: try JSONSerialization.data(withJSONObject: value, options: [.sortedKeys]), as: UTF8.self) + "\n")
        }
    }
}
