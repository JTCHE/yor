import Foundation

/// The space menu (SpaceMenuLayout) on Windows and Linux: which rows the interface draws, by their names there, and what
/// one does first. The interface has the Mac's words for them.
public enum DesktopSpaceMenu {
    /// Where it was opened: the header's ••• and right-click, the list's empty part, a dock icon, a card of the Library's.
    public enum Place: String, CaseIterable, Sendable {
        case header, list, dock, library

        public var origin: SpaceMenuLayout.Origin {
            switch self {
            case .header, .list: .header
            case .dock: .dock
            case .library: .library
            }
        }

        /// The header's own menu turns the name into a field; the others open Arc's dialog (SpaceRenameDialog).
        public var renamesInPlace: Bool { self == .header }
    }

    /// Rows with nothing behind them here yet.
    public static let missing: Set<SpaceMenuLayout.Item> = [.liveFolders, .defaultContainer]

    /// The menu's groups, `list`'s being the header's.
    public static func sections(spaceCount: Int, incognito: Bool, headerHidden: Bool, at place: Place) -> [[String]] {
        SpaceMenuLayout.sections(spaceCount: spaceCount, incognito: incognito, headerHidden: headerHidden, from: place.origin)
            .map { $0.filter { !missing.contains($0) }.map { "\($0)" } }.filter { !$0.isEmpty }
    }

    /// A pressed row, told as "dock.rename".
    public struct Press: Equatable, Sendable {
        public var place: Place
        public var item: SpaceMenuLayout.Item

        public init?(_ name: String) {
            let parts = name.split(separator: ".")
            guard parts.count == 2, let place = Place(rawValue: String(parts[0])), let item = Self.items[String(parts[1])] else { return nil }
            (self.place, self.item) = (place, item)
        }

        private static let items: [String: SpaceMenuLayout.Item] = Dictionary(uniqueKeysWithValues: [
            SpaceMenuLayout.Item.changeIcon, .rename, .editTheme, .setProfile, .searchEngine, .newFolder, .export, .manageSpaces,
            .hideSpaceHeader, .showSpaceHeader, .delete,
        ].map { ("\($0)", $0) })

        public func opensSpaceFirst(spaceIsOpen: Bool) -> Bool {
            SpaceMenuLayout.opensSpaceFirst(item, from: place.origin, spaceIsOpen: spaceIsOpen)
        }
    }
}
