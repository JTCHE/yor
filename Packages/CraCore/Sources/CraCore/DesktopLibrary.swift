import Foundation

/// A window's Library on Windows and Linux: the page it shows, its search and its filters, as LibraryView keeps them.
public struct DesktopLibrary: Equatable, Sendable {
    /// Of Arc's pages, those this app has: the others aren't on its rail.
    static let made: Set<LibraryPage> = [.media, .downloads, .spaces, .boosts, .archive]
    public static func offered(incognito: Bool) -> [LibraryPage] { LibraryPage.offered(incognito: incognito).filter(made.contains) }

    /// Nil while it is closed.
    public private(set) var page: LibraryPage?
    /// The page the Library button comes back on.
    public private(set) var last = LibraryPage.downloads
    public private(set) var query = ""
    /// The filter's panel is in the search's place.
    public private(set) var filtering = false
    public private(set) var archive = ArchiveFilter()
    public private(set) var downloads = DownloadFilter()
    /// How many rows are told: more as the list is scrolled.
    public private(set) var room = Self.step
    static let step = 100

    public init() {}

    public mutating func show(_ wanted: LibraryPage, incognito: Bool) {
        let page = Self.offered(incognito: incognito).contains(wanted) ? wanted : .downloads
        if page != self.page { (query, filtering, room) = ("", false, Self.step) }
        self.page = page
        last = page.remembered
    }

    /// Its search and filters go with it.
    public mutating func leave() {
        let last = last
        self = .init()
        self.last = last
    }

    /// Its button and shortcut (`requested` nil), or a page's own.
    public mutating func toggle(_ requested: LibraryPage? = nil, incognito: Bool) {
        switch LibraryShortcut.step(requested: requested, shown: page) {
        case .show: show(requested ?? last, incognito: incognito)
        case .close: leave()
        }
    }

    public mutating func search(_ text: String) { (query, room) = (text, Self.step) }
    public mutating func more() { room += 2 * Self.step }
    public mutating func filter(_ on: Bool) { filtering = on && hasFilter }

    public var hasFilter: Bool { page == .archive || page == .downloads }
    public var filterActive: Bool { page == .archive ? !archive.isEmpty : page == .downloads && !downloads.isEmpty }

    /// A chip of the filter, by the ids `chips` gives.
    public mutating func pick(_ chip: String) {
        func flip<T: Hashable>(_ set: inout Set<T>, _ v: T) { if set.remove(v) == nil { set.insert(v) } }
        room = Self.step
        guard page == .archive else { return flip(&downloads.profiles, chip) }
        switch chip {
        case "auto": flip(&archive.closed, .auto)
        case "manual": flip(&archive.closed, .manual)
        case "little": flip(&archive.places, .littleWindow)
        default: if let id = UUID(uuidString: chip) { flip(&archive.places, .space(id)) }
        }
    }

    public struct Chip: Codable, Equatable, Sendable { public var id: String; public var label: String; public var on: Bool }
    public struct Question: Codable, Equatable, Sendable { public var title: String; public var chips: [Chip] }

    public func questions(spaces: [(id: UUID, title: String)], profiles: [(id: String, name: String)]) -> [Question] {
        guard page == .archive else {
            return [.init(title: L10n.tr("Profiles"), chips: profiles.map { .init(id: $0.id, label: $0.name, on: downloads.profiles.contains($0.id)) })]
        }
        return [
            .init(title: L10n.tr("How was the tab closed?"), chips: [.init(id: "auto", label: L10n.tr("Auto-Closed"), on: archive.closed.contains(.auto)),
                                                            .init(id: "manual", label: L10n.tr("Manually Closed"), on: archive.closed.contains(.manual))]),
            .init(title: L10n.tr("Where was the tab?"), chips: [.init(id: "little", label: L10n.tr("Little Window"), on: archive.places.contains(.littleWindow))]
                + spaces.map { .init(id: $0.id.uuidString, label: $0.title, on: archive.places.contains(.space($0.id))) }),
        ]
    }

    private var needle: String { query.lowercased().trimmingCharacters(in: .whitespaces) }

    public func shows(_ e: ArchivedItem) -> Bool {
        archive.shows(e) && (needle.isEmpty || e.item.displayTitle.lowercased().contains(needle) || e.item.tab?.url.lowercased().contains(needle) == true)
    }

    /// A running or failed one has no profile to pick.
    public func shows(_ e: DownloadList.Listed) -> Bool {
        guard case .finished(let e) = e else { return downloads.isEmpty }
        return downloads.shows(profile: e.profile ?? "Default")
    }

    /// The page with no row; `any`: it has some that the search or the filter leaves out.
    public func empty(any: Bool) -> (title: String, detail: String?) {
        any ? (L10n.tr("No matches"), nil) : (L10n.tr("Nothing here yet!"), page == .archive ? L10n.tr("Tabs you close end up here.") : L10n.tr("Come back after you’ve found some cool stuff to save."))
    }

    /// The rows under their days, in the order they come.
    public static func byDay<T>(_ items: some Sequence<T>, now: Date, calendar: Calendar = .current, date: (T) -> Date) -> [(day: String, items: [T])] {
        let written = DesktopLanguage.dates()
        written.calendar = calendar
        written.timeZone = calendar.timeZone
        written.dateStyle = .medium
        var days: [(day: String, items: [T])] = [], at: [Date: Int] = [:]
        let today = calendar.startOfDay(for: now), yesterday = calendar.date(byAdding: .day, value: -1, to: today)
        for item in items {
            let day = calendar.startOfDay(for: date(item))
            if let i = at[day] { days[i].items.append(item); continue }
            at[day] = days.count
            days.append((day == today ? L10n.tr("Today") : day == yesterday ? L10n.tr("Yesterday") : written.string(from: day), [item]))
        }
        return days
    }
}
