import Foundation

/// A closed folder's preview on Windows and Linux (UI/Sidebar/FolderPreview.swift): its tabs, the last used first.
public struct DesktopFolderPreview: Encodable, Equatable, Sendable {
    public struct Tab: Encodable, Equatable, Sendable {
        public var id: UUID
        /// "15 hours ago".
        public var age: String
    }
    public var id: UUID
    public var title: String
    public var tabs: [Tab]
    /// Dia's + row after them [TabGroupCards.previewAddsTab].
    public var adds: Bool
    public var height: Double

    /// `items`: SidebarStore.tabs(under:). Nil when it has none to show, or is open.
    public init?(folder: SidebarItem, expanded: Bool, items: [SidebarItem], cards: Bool, now: Date = Date()) {
        guard folder.isFolder, !expanded, !items.isEmpty else { return nil }
        let group: TabGroupCards.Group = folder.isLiveFolder ? .liveFolder : folder.isTabGroup ? .tidyTabs : folder.isLinkGroup ? .linkGroup : .folder
        id = folder.id
        title = folder.title ?? TabGroupEdits.containerName(cards: cards)
        tabs = items.map { ($0.id, $0.tab?.timeLastActiveAt ?? $0.createdAt) }.sorted { $0.1 > $1.1 }.map { .init(id: $0.0, age: Self.age(of: $0.1, now: now)) }
        adds = TabGroupCards.previewAddsTab(group, cards: cards)
        height = min(Look.searchHeight + 1 + Double(FolderPreviewRows.listInset) + Double(tabs.count + (adds ? 1 : 0)) * Double(FolderPreviewRows.rowPitch), Look.maxHeight)
    }

    /// RelativeDateTimeFormatter's full, numeric words, in Cra's language.
    static func age(of date: Date, now: Date) -> String {
        guard now.timeIntervalSince(date) >= 60 else { return L10n.tr("Just now") }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .current
        let past = calendar.dateComponents([.year, .month, .weekOfMonth, .day, .hour, .minute], from: date, to: now)
        let parts: [(Int?, DesktopLanguage.Age)] = [(past.year, .year), (past.month, .month), (past.weekOfMonth, .week), (past.day, .day), (past.hour, .hour), (past.minute, .minute)]
        let (n, unit) = parts.first { ($0.0 ?? 0) > 0 } ?? (1, .minute)
        return DesktopLanguage.ago(n ?? 1, unit)
    }

    /// FolderPreviewMetrics.
    public enum Look {
        public static let width = 240.0, maxHeight = 320.0, corner = 10.0, searchHeight = 48.0
        public static let rowFill = 44.0, rowCorner = 4.0, sideInset = 4.0, iconCentre = 20.0, textX = 36.0
        public static let gap = 4.0, windowInset = 18.0, hiddenScale = 0.8
        public static let openDelay = 0.38, motion = 0.1, closeGrace = 0.1
    }
}
