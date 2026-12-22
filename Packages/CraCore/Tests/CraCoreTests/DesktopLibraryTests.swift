@testable import CraCore
import Foundation
import Testing

@Suite struct DesktopLibraryTests {
    private let space = UUID()
    private func tab(_ title: String, _ url: String, _ reason: ArchiveReason = .manual, little: Bool = false) -> ArchivedItem {
        .init(archivedAt: Date(), reason: reason, sourceSpaceID: little ? nil : space, wasPinned: false, item: SidebarItem(id: UUID(), parentID: nil, title: nil, children: [], isUnread: false, createdAt: Date(), data: .tab(TabData(url: url, title: title))), fromLittleWindow: little)
    }

    @Test func itOpensOnThePageLastShown() {
        var library = DesktopLibrary()
        library.toggle(incognito: false)
        #expect(library.page == .downloads)
        library.toggle(.archive, incognito: false)
        #expect(library.page == .archive)
        library.toggle(.archive, incognito: false)
        #expect(library.page == nil)
        library.toggle(incognito: false)
        #expect(library.page == .archive)
        library.toggle(incognito: false)
        #expect(library.page == nil)
    }

    @Test func onlyWhatThisAppHasIsOnTheRail() {
        #expect(DesktopLibrary.offered(incognito: false) == [.media, .downloads, .easels, .spaces, .boosts, .archive])
        #expect(DesktopLibrary.offered(incognito: true) == [.media, .downloads, .easels])
        var library = DesktopLibrary()
        library.show(.archive, incognito: true)
        #expect(library.page == .downloads)
    }

    @Test func aPageStartsWithNoSearchAndTheFiltersGoWithTheLibrary() {
        var library = DesktopLibrary()
        library.show(.archive, incognito: false)
        library.search("a")
        library.filter(true)
        library.pick("auto")
        library.show(.downloads, incognito: false)
        #expect(library.query.isEmpty && !library.filtering && !library.filterActive)
        library.show(.archive, incognito: false)
        #expect(library.filterActive)
        library.leave()
        library.show(.archive, incognito: false)
        #expect(!library.filterActive)
        library.show(.spaces, incognito: false)
        library.filter(true)
        #expect(!library.filtering)
    }

    @Test func searchAndFilterNarrowTheArchive() {
        var library = DesktopLibrary()
        library.show(.archive, incognito: false)
        let all = [tab("Weather", "https://meteo.example/paris", .auto), tab("News", "https://news.example"), tab("Card", "https://card.example", little: true)]
        func shown() -> [String] { all.filter(library.shows).map(\.item.displayTitle) }
        library.search(" PARIS ")
        #expect(shown() == ["Weather"])
        library.search("")
        library.pick("manual")
        #expect(shown() == ["News", "Card"])
        library.pick(space.uuidString)
        #expect(shown() == ["News"])
        library.pick("little")
        #expect(shown() == ["News", "Card"])
        let asked = library.questions(spaces: [(space, "Work")], profiles: [])
        #expect(asked.map(\.title) == ["How was the tab closed?", "Where was the tab?"])
        #expect(asked[1].chips.map(\.label) == ["Little Window", "Work"] && asked[1].chips.allSatisfy(\.on))
    }

    @Test func rowsGoUnderTheirDays() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Paris")!
        let now = calendar.date(from: DateComponents(year: 2026, month: 12, day: 22, hour: 1))!
        let days = DesktopLibrary.byDay([0.0, 0.5, 2, 26, 60].map { now - $0 * 3600 }, now: now, calendar: calendar) { $0 }
        #expect(days.prefix(2).map(\.day) == ["Today", "Yesterday"])
        #expect(days.map(\.items.count) == [2, 1, 1, 1])
    }

    #if !canImport(CoreGraphics)
    @Test func theInterfaceDrawsCraCoresRail() throws {
        let root = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let file = root.appending(path: "desktop/ui/src/rail.json")
        if ProcessInfo.processInfo.environment["CRA_UPDATE_LOOK"] != nil { try DesktopRail.json.write(to: file, atomically: true, encoding: .utf8) }
        #expect(try String(contentsOf: file, encoding: .utf8) == DesktopRail.json)
        let mac = try String(contentsOf: root.appending(path: "Sources/Cra/UI/Sidebar/SpacesManagerView.swift"), encoding: .utf8), cards = DesktopRail.Cards()
        for (name, value) in [("card", cards.card), ("gap", cards.gap), ("lead", cards.lead), ("inset", cards.inset), ("plus", cards.plus), ("plusGap", cards.plusGap), ("trail", cards.trail)] {
            #expect(mac.contains("static let \(name): CGFloat = \(value == value.rounded() ? String(Int(value)) : String(value))\n"))
        }
    }
    #endif
}
