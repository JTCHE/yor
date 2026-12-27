#if canImport(CoreGraphics)
import CoreGraphics
#endif
import Foundation

/// A drag in the sidebar on Windows and Linux. The Mac's list resolves it on AppKit's rows (SpaceListView.resolve); there
/// the interface draws the rows, so it decides as the pointer moves (desktop/ui/src/drop.ts), and `samples` hold it to this.
public enum DesktopDrag {
    public enum Kind: String, Codable, Sendable, CaseIterable { case tab, split, folder }

    /// The row under the pointer.
    public struct Row: Codable, Equatable, Sendable {
        public var kind: Kind
        /// Its place in its list.
        public var index: Int
        /// A folder that shows what it holds.
        public var open = false
        public var panes = 1
        /// A live folder, or a row in one: it fills itself.
        public var live = false
        /// A Tidy Tabs group.
        public var tidy = false
        /// One of the dragged rows, or in one of them.
        public var own = false
        /// A folder whose first row is the dragged one.
        public var first = false
        /// A tab or a split whose page is the one in the window.
        public var shown = false

        public init(_ kind: Kind, index: Int = 3, open: Bool = false, panes: Int = 1, live: Bool = false, tidy: Bool = false, own: Bool = false, first: Bool = false, shown: Bool = false) {
            (self.kind, self.index, self.open, self.panes, self.live, self.tidy, self.own, self.first, self.shown) = (kind, index, open, panes, live, tidy, own, first, shown)
        }
    }

    /// What the pointer carries.
    public struct Carried: Codable, Equatable, Sendable {
        /// `rows`: a folder or a split is among them. `link`: from a page or another program.
        public enum What: String, Codable, Sendable, CaseIterable { case tabs, rows, link }
        public var what: What
        public var count = 1
        /// Its place in the list of the row under the pointer, when it comes from there.
        public var at: Int?
        /// A folder; and a Tidy Tabs group.
        public var folder = false
        public var tidy = false

        public init(_ what: What, count: Int = 1, at: Int? = nil, folder: Bool = false, tidy: Bool = false) {
            (self.what, self.count, self.at, self.folder, self.tidy) = (what, count, at, folder, tidy)
        }
    }

    public enum Place: String, Codable, Sendable {
        case before, after
        /// In the folder or the split.
        case into
        /// First in the open folder, under its name.
        case top
        /// Side by side with the tab.
        case split
    }

    public struct Landing: Equatable, Sendable {
        /// Nil: letting go changes nothing.
        public var place: Place?
        /// The pointer is on a tab's middle, where a rest makes a split (SidebarSplitHold).
        public var holds = false
        /// A rest here opens the row (SidebarSpring).
        public var opens = false
    }

    /// `share`: how far down the row the pointer is. `rested`: it has been on its middle for SidebarSplitHold's wait.
    /// `limit`: SplitPaneLimit's. `cards`: "Open folders on cards", where a group goes into a group (GroupNesting).
    public static func landing(_ carried: Carried, over row: Row, share: Double, rested: Bool = false, limit: Int = SplitPaneLimit.arc, cards: Bool = false) -> Landing {
        guard !row.own else { return Landing() }
        let middle = (0.25..<0.75).contains(share), half: Place = share < 0.5 ? .before : .after
        var out = Landing()
        switch row.kind {
        case .folder: out.place = middle ? .into : share < 0.25 ? .before : row.open ? .top : .after
        case .tab where middle && carried.what == .tabs && !row.live && SplitDropPicks.fit(carried.count, into: 1, limit: limit):
            out = Landing(place: rested ? .split : half, holds: true)
        case .split where middle && carried.what == .tabs: out.place = SplitDropPicks.fit(carried.count, into: row.panes, limit: limit) ? .into : nil
        default: out.place = middle && carried.what == .link ? nil : half
        }
        // Next to itself.
        if carried.count == 1, let at = carried.at, out.place == .before && (row.index == at || row.index == at + 1) || out.place == .after && (row.index + 1 == at || row.index == at) { out.place = nil }
        if carried.count == 1, row.first, out.place == .top { out.place = nil }
        let goesIn = out.place == .into || out.place == .top
        if row.live, goesIn || row.kind != .folder && carried.at == nil { out.place = nil }
        if cards, goesIn, row.kind == .folder, carried.tidy || row.tidy && carried.folder { out.place = nil }
        let rests: SidebarSpring.Row = row.kind == .folder ? .folder(open: row.open, takes: out.place == .into) : .page(shown: row.shown)
        out.opens = SidebarSpring.opens(rests, fraction: share, sidebarItem: carried.what != .link)
        return out
    }

    /// How long a drag rests on a row before the row blinks and opens. The Mac asks its spring loading, which waits this long
    /// unless it is set otherwise; Windows and Linux have no such setting.
    public static let springWait = 0.5

    // MARK: What the interface is told

    /// Seconds and points.
    static var numbers: [String: Any] {
        [
            "hold": SidebarSplitHold.delay,
            "spring": ["wait": springWait, "blink": SidebarSpring.blink],
            "edge": ["inner": Double(SidebarEdgeDrag.inner), "outer": Double(SidebarEdgeDrag.outer), "delay": SidebarEdgeDrag.delay],
            "float": ["lift": Double(SidebarDragGap.lift), "opacity": Double(SidebarDragGap.opacity), "less": Double(40 - SidebarDragGap.floatingHeight(row: 40))],
            "stack": ["fold": SidebarDragGap.foldAfter, "step": Double(SidebarDragGap.stackStep), "badge": Double(SidebarDragGap.badgeHeight), "out": Double(SidebarDragGap.badgeOut)],
            "link": Double(SplitDropProposal.linkEdgeBand),
            "cards": ["pad": Double(SidebarFolderCards.pad), "between": Double(SidebarFolderCards.between), "above": Double(SidebarDragGap.intoAbove),
                      "below": Double(SidebarDragGap.intoBelow(group: false)), "belowGroup": Double(SidebarDragGap.intoBelow(group: true))],
        ]
    }

    /// Every one of `carried` over every one of `rows`, at each of `shares` down it, at once and rested on cards: a letter for
    /// where it lands (before, after, into, top, split; "-": nowhere), a capital where a rest makes a split. `opens`: whether a
    /// rest opens the row, "x", at each of `shares`.
    static var samples: [String: Any] {
        let rows = [Row(.tab), .init(.tab, live: true), .init(.tab, own: true), .init(.split, panes: 2), .init(.split, panes: 4), .init(.folder), .init(.folder, open: true),
                    .init(.folder, open: true, live: true), .init(.folder, open: true, tidy: true), .init(.folder, open: true, first: true),
                    .init(.folder, live: true), .init(.tab, shown: true), .init(.split, panes: 2, shown: true)]
        let carried = [Carried(.tabs), .init(.tabs, at: 2), .init(.tabs, at: 3), .init(.tabs, at: 4), .init(.tabs, count: 3), .init(.tabs, count: 5, at: 3), .init(.rows, folder: true),
                       .init(.rows, folder: true, tidy: true), .init(.rows, count: 2), .init(.link)]
        let shares = [0.1, 0.25, 0.4, 0.6, 0.75, 0.9]
        let lands = carried.map { c in rows.map { r in
            shares.flatMap { share in [false, true].map { late -> String in
                let landing = landing(c, over: r, share: share, rested: late, cards: late), letter = landing.place.map { String($0.rawValue.first!) } ?? "-"
                return landing.holds ? letter.uppercased() : letter
            } }.joined()
        } }
        let opens = carried.map { c in rows.map { r in shares.map { landing(c, over: r, share: $0).opens ? "x" : "-" }.joined() } }
        return ["carried": carried.map(told), "rows": rows.map(told), "shares": shares, "lands": lands, "opens": opens]
    }

    /// "Open folders on cards" (SidebarDragGap): for a list, the rows as drawn (-1: the gap) for each of what may be dragged and each
    /// place; and at every height, on which side of a card a drop is kept or between which two it goes.
    static var gaps: [String: Any] {
        let names = ["a", "f", "f1", "f2", "g", "g1", "h", nil, "b", "c"], depths: [Int?] = [0, 0, 1, 1, 0, 1, 0, nil, 0, 0], open = [1, 4]
        let ids = Dictionary(uniqueKeysWithValues: names.compactMap { $0 }.map { ($0, UUID()) }), called = Dictionary(uniqueKeysWithValues: ids.map { ($1, $0) })
        let rows = zip(names, depths).map { SidebarDragGap.Row(item: $0.flatMap { ids[$0] }, depth: $1) }
        let lists: [(String, [String])] = [("pinned", ["a", "f", "g", "h"]), ("f", ["f1", "f2"]), ("g", ["g1"]), ("today", ["b", "c"])]
        var cases: [[String: Any]] = [], bands: [[String: Any]] = []
        for picks in [["a"], ["f"], ["f2"], ["a", "c"], ["h"], ["z"]] {
            let lifted = SidebarDragGap.lifted(Set(picks.compactMap { ids[$0] }), rows: rows)
            func add(_ row: String, _ at: String, _ place: SidebarDragGap.Place?) {
                guard let place else { return }
                let order = SidebarDragGap.order(count: rows.count, lifted: lifted, place: place)
                cases.append(["picks": picks, "row": row, "at": at, "order": order.map { $0 ?? -1 }, "opens": place.opens ?? -1, "depth": place.depth])
                guard at == "before" || at == "after" else { return }
                // A row is 40 high and 1 from the next.
                var y: CGFloat = 0
                let drawn = order.map { i in i.map { rows[$0] } ?? .init(item: nil, depth: place.depth) }
                let plan = SidebarFolderCards.plan(depths: drawn.map(\.depth), open: order.map { $0.map(open.contains) ?? false })
                let frames = drawn.indices.map { i in
                    y += plan.above[i]
                    defer { y += 41 + plan.below[i] }
                    return CGRect(x: 0, y: y, width: 200, height: 40)
                }
                let cards = plan.cards.map { ($0, SidebarFolderCards.frame(of: $0, rows: frames, area: .zero, indent: 0)) }
                let gap = order.firstIndex(of: nil)
                let says = stride(from: CGFloat(0), to: y, by: 1).map { y -> String in
                    let next = SidebarDragGap.between(pointerY: y, plan: plan, frames: frames, items: drawn.map(\.item), gap: gap, group: picks == ["h"], restTop: { called[$0] == "g" ? 140 : nil })
                    let kept = SidebarDragGap.keep(pointerY: y, plan: plan, frames: frames, items: drawn.map(\.item), inside: { called[$0] == "g" })
                    return next.flatMap { called[$0]?.uppercased() } ?? kept.map { $0.end == .top ? "t" : "b" } ?? "-"
                }.joined()
                bands.append(["cards": cards.map { ["first": $0.first, "last": $0.last, "level": $0.level, "folder": drawn[$0.first].item.flatMap { called[$0] } ?? "", "top": Double($1.minY), "bottom": Double($1.maxY)] as [String: Any] },
                              "gap": gap ?? -1, "group": picks == ["h"], "says": says])
            }
            for (list, children) in lists {
                let parent = ids[list] ?? UUID(), kids = children.compactMap { ids[$0] }
                for (i, child) in children.enumerated() {
                    add(child, "before", SidebarDragGap.place(insertAt: i, children: kids, parent: parent, rows: rows))
                    if i + 1 == children.count { add(child, "after", SidebarDragGap.place(insertAt: i + 1, children: kids, parent: parent, rows: rows)) }
                }
            }
            for (folder, open) in [("f", true), ("g", true), ("h", false)] { add(folder, "into", SidebarDragGap.place(into: ids[folder]!, open: open, rows: rows)) }
        }
        return ["rows": zip(names, depths).map { ["id": $0 ?? "", "depth": $1 ?? -1] as [String: Any] }, "cases": cases, "bands": bands]
    }

    private static func told(_ value: some Encodable) -> Any {
        (try? JSONSerialization.jsonObject(with: JSONEncoder().encode(value))) ?? NSNull()
    }
}
