#if canImport(CoreGraphics)
import CoreGraphics
#else
import Foundation
#endif
import Foundation

/// The panes on screen on Windows and Linux: where each one is, the dividers between them and what a drag of one or a tab
/// dropped over them does, whichever of Arc's row, the grid or the stacks the split shows in (`ShellView.paneLayout` and
/// `paneDrag` on the Mac). Every rectangle and point is in the panes' area with y downward, as the interface draws.
public struct DesktopSplit: Equatable {
    /// The room a dragged tab opens (`ShellView.dropRegionID`).
    public static let regionID = UUID(uuid: (0xD5, 0x09, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1))

    public struct Frame: Codable, Equatable, Sendable {
        public var x, y, width, height: Double
        public init(x: Double, y: Double, width: Double, height: Double) {
            (self.x, self.y, self.width, self.height) = (x, y, width, height)
        }
        /// AppKit's rectangle, y up, in an area `height` tall; and back.
        init(_ r: CGRect, in area: CGSize) {
            self.init(x: Double(r.minX), y: Double(area.height - r.maxY), width: Double(r.width), height: Double(r.height))
        }
    }

    public struct Divider: Codable, Equatable, Sendable {
        public var frame: Frame
        /// Between two panes side by side: dragged left and right.
        public var sideways: Bool
    }

    public var ids: [UUID]
    public var data: SplitData
    public var area: CGSize
    public var gap: Double
    /// Links ▸ "Show four panes as a grid" and "Stack panes in a split".
    public var grid: Bool
    public var stacking: Bool
    public var limit: Int
    /// Where a dragged tab would go, while one is over the panes.
    public var drop: SplitDropProposal.Target?

    public init(ids: [UUID], data: SplitData, area: CGSize, gap: Double = Double(SplitPaneLayout.Constants.gap), grid: Bool = false,
                stacking: Bool = true, limit: Int = SplitPaneLimit.arc, drop: SplitDropProposal.Target? = nil) {
        (self.ids, self.data, self.area, self.gap, self.grid, self.stacking, self.limit, self.drop) = (ids, data, area, gap, grid, stacking, limit, drop)
    }

    private enum Shape { case row(SplitPaneLayout), grid(SplitGridLayout), stacks(SplitStackLayout) }

    private var stacks: SplitStacks? {
        SplitStacks.applies(data.stacks, ids: ids, enabled: stacking) ? data.stacks?.pruned(to: ids) : nil
    }
    public var showsGrid: Bool { stacks == nil && SplitGridLayout.applies(panes: ids.count, enabled: grid) }
    /// Whether a tab can be stacked with a pane.
    public var canStack: Bool { stacking && !showsGrid }
    /// The stacks' lines as they show; nil in a row or a grid.
    public var lines: [[UUID]]? { stacks?.lines }

    private func shape(_ drop: SplitDropProposal.Target? = nil) -> Shape {
        var stacks = stacks, orientation = data.orientation
        switch drop {
        case .stack(let s)? where ids.indices.contains(s.index):
            let base = stacks ?? SplitStacks.lines(of: ids, widthFactors: data.widthFactors)
            stacks = base.stacking(Self.regionID, with: ids[s.index], after: s.after)
        case .insert(let i)? where stacks != nil:
            stacks = stacks?.insertingLine(Self.regionID, at: stacks?.line(startingAt: i.index) ?? 0)
        default: break
        }
        if let stacks, stacks.isStacked {
            var layout = SplitStackLayout(ids: stacks.order, stacks: stacks, orientation: orientation, containerSize: area)
            layout.gap = CGFloat(gap)
            return .stacks(layout)
        }
        let factors = SplitPaneLayout.normalizedFactors(ids: ids, stored: data.widthFactors)
        var panes = ids.map { SplitPaneLayout.Pane(id: $0, factor: factors[$0] ?? 0) }
        if let insert = drop?.insert {
            panes = SplitDropProposal.panes(panes, inserting: Self.regionID, at: insert)
            orientation = insert.orientation
        }
        if SplitGridLayout.applies(panes: panes.count, enabled: grid) {
            var layout = SplitGridLayout(ids: panes.map(\.id), orientation: orientation, containerSize: area, factors: data.grid ?? .init())
            layout.gap = CGFloat(gap)
            return .grid(layout)
        }
        var layout = SplitPaneLayout(panes: panes, orientation: orientation, containerSize: area)
        layout.gap = CGFloat(gap)
        return .row(layout)
    }

    private func result(_ drop: SplitDropProposal.Target? = nil) -> SplitPaneLayout.Result {
        switch shape(drop) {
        case .row(let l): l.compute()
        case .grid(let l): l.compute()
        case .stacks(let l): l.compute()
        }
    }

    /// Each pane's card, and the drop's room under `regionID`.
    public var frames: [UUID: Frame] { result(drop).frames.mapValues { Frame($0, in: area) } }

    /// None while a tab is dragged over the panes: they are moving.
    public var dividers: [Divider] {
        guard drop?.opensRegion != true else { return [] }
        let r = result()
        return zip(r.gaps, r.dividers).map { Divider(frame: Frame($0, in: area), sideways: $1.axis == .horizontal) }
    }

    /// The split after divider `index` moved `delta` points (right or down) from where `self` has it, and whether it snapped.
    /// Nil, a double-click on it: the two beside it get the same size and the others keep theirs, as in Arc.
    public func dragging(_ index: Int, by delta: Double?) -> (data: SplitData, snapped: Bool)? {
        var out = data
        let dividers = result().dividers
        guard dividers.indices.contains(index) else { return nil }
        let snapped: Bool, delta = delta.map { CGFloat($0) }
        switch shape() {
        case .row(let l):
            let moved = l.dragging(dividerAfter: index, by: delta)
            out.widthFactors = moved.factors.mapValues(Double.init)
            snapped = moved.snapped
        case .grid(let l): (out.grid, snapped) = { ($0.factors, $0.snapped) }(l.draggingSnap(dividers[index], by: delta))
        case .stacks(let l): (out.stacks, snapped) = { ($0.stacks, $0.snapped) }(l.draggingSnap(dividers[index], by: delta))
        }
        return (out, snapped)
    }

    /// What letting a tab go at (`x`, `y`) would do, from what is proposed now (`drop`). `link`: a page's link, which only a pane's edges take.
    public func proposal(x: Double, y: Double, sidebarSide: Bool, sidebarOn: SidebarSide = .left, link: Bool = false) -> SplitDropProposal.Target? {
        SplitDropProposal.propose(at: point(x, y), ids: ids, frames: result().frames, orientation: data.orientation,
                                  area: CGRect(origin: .zero, size: area), region: result(drop).frames[Self.regionID], current: drop,
                                  sidebarSide: sidebarSide, sidebarOn: sidebarOn, link: link, paneLimit: limit, stacking: canStack, lines: lines)
    }

    /// The room opens along the split, a stacked one across it (`ShellView.setDropPreview`): from a sliver at its middle.
    public var regionSideways: Bool { (drop?.insert?.orientation ?? (data.orientation == .horizontal ? .vertical : .horizontal)) == .horizontal }

    /// `pane` dragged by its bar from (`x`, `y`) (`PaneMoveDrag`); nil when it has no other to move among.
    public func lifting(_ pane: UUID, x: Double, y: Double) -> SplitPaneMove? {
        SplitPaneMove(pane: pane, children: ids, data: data, frames: result().frames, area: CGRect(origin: .zero, size: area),
                      stacking: stacking, grid: showsGrid, start: point(x, y))
    }

    /// Where the pointer is, as the panes' decisions take it: y up.
    public func point(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: x, y: Double(area.height) - y) }

    /// As it would be with the pane carried by `move` let go now; `self` once its panes are no longer those that `move` began with.
    public func showing(_ move: SplitPaneMove?) -> DesktopSplit {
        guard let move, move.children == ids, let result = move.result(from: data) else { return self }
        var out = self
        (out.ids, out.data) = (result.children, result.data)
        return out
    }

    /// The pane on that side of `pane` (Focus Pane Left, Right, Up, Down).
    public func neighbor(of pane: UUID, _ direction: SplitPaneFocus.Direction, recent: [UUID]) -> UUID? {
        SplitPaneFocus.neighbor(of: pane, direction, frames: result().frames, recent: recent)
    }

}

/// A page's bar (`PaneToolbarView`) as the interface draws it: every button it can carry, those it shows only while the
/// pointer is over it marked.
public struct DesktopPaneBar: Codable, Equatable, Sendable {
    public struct Item: Codable, Equatable, Sendable {
        public var kind: String
        public var enabled = true
        /// A pinned extension's.
        public var id: String?
        /// Only while the pointer is over the bar: another pane has the focus.
        public var onHover = false
        /// Reader's, filled while it is open; Translate's, on a translated page.
        public var on: Bool?
    }

    public var left: [Item]
    public var right: [Item]
    /// The address, its host between two dim runs; all empty in a pane with no page, which shows `ToolbarComposition.placeholder`.
    public var lead = "", host = "", path = ""
    public var loading = false
    /// CSS colours, nil on an empty pane, which shows the window through its bar.
    public var fill: String?
    public var ink, dim, hover: String?
    /// Under the pointer on the address.
    public var addressHover: String?
    public var rule: String?
    /// Over a Developer Mode site (DesktopDeveloperBar.swift).
    public var developer: Developer?

    /// `translate`: the page offers it, and whether it is translated.
    public init(empty: Bool, inSplit: Bool, sidebarVisible: Bool, focused: Bool, back: Bool = false, forward: Bool = false, loading: Bool = false,
                pinned: [String] = [], address: ToolbarAddressText? = nil, colour: String? = nil, reader: ToolbarComposition.ReaderButton = .none, translate: Bool? = nil) {
        func composition(hovered: Bool) -> ToolbarComposition {
            ToolbarComposition(kind: empty ? .emptyPane : .normal, inSplit: inSplit, sidebarVisible: sidebarVisible, focusedPane: focused, hovered: hovered,
                               canGoBack: back, canGoForward: forward, isLoading: loading, pinnedExtensions: pinned, translatable: translate != nil, reader: reader)
        }
        let rest = composition(hovered: false), all = composition(hovered: true)
        let items = { (full: [ToolbarComposition.Item], shown: [ToolbarComposition.Item]) in
            full.map { item in
                var out = Item(item, onHover: !shown.contains(item))
                if item == .translate, translate == true { out.on = true }
                return out
            }
        }
        left = items(all.left, rest.left)
        right = items(all.right, rest.right)
        self.loading = loading
        guard !empty, let address else { return }
        (lead, host, path) = (address.lead, address.host, address.path)
        // PaneToolbarView.build's inks on the page's colour.
        let light = ToolbarColor.isLight(hex: colour)
        fill = colour ?? "#FFFFFF"
        ink = light ? "rgb(0 0 0 / 0.6)" : "#E4E0D4"
        dim = light ? "rgb(0 0 0 / 0.55)" : "rgb(240 230 204 / 0.9)"
        hover = Self.css(ToolbarColor.hover(light: light))
        addressHover = Self.css(ToolbarColor.addressHover(light: light))
        rule = ToolbarColor.cardRule(light: light).map(Self.css)
    }

    private static func css(_ f: ToolbarColor.Fill) -> String { "rgb(\(f.white == 0 ? "0 0 0" : "255 255 255") / \(f.alpha))" }

    /// A Peek card's (PeekBarView): back, forward and refresh, and the address in the middle.
    /// `human`: the address as the command bar shortens it.
    public init(peek url: String, human: String, back: Bool, forward: Bool, loading: Bool, colour: String?) {
        let host = AppSettings.siteKey(for: url) ?? human, light = ToolbarColor.isLight(hex: colour)
        self.init(empty: false, inSplit: false, sidebarVisible: true, focused: true, back: back, forward: forward, loading: loading,
                  address: ToolbarAddressText(host: host, path: human.hasPrefix(host) ? String(human.dropFirst(host.count)) : ""), colour: colour)
        right = []
        ink = light ? "rgb(0 0 0 / 0.8)" : "#E4E0D4"
        dim = light ? "rgb(0 0 0 / 0.6)" : "rgb(240 230 204 / 0.9)"
        rule = nil
    }
}

extension DesktopPaneBar.Item {
    init(_ item: ToolbarComposition.Item, onHover: Bool) {
        self.init(kind: "", onHover: onHover)
        switch item {
        case .back(let on): (kind, enabled) = ("back", on)
        case .forward(let on): (kind, enabled) = ("forward", on)
        case .reload(_, let on): (kind, enabled) = ("reload", on)
        case .pinnedExtension(let id): (kind, self.id) = ("extension", id)
        case .toggleSidebar: kind = "toggleSidebar"
        case .extensions: kind = "sites"
        case .addSplit: kind = "addSplit"
        case .splitOptions: kind = "options"
        case .closePane: kind = "close"
        case .reader(let open): (kind, on) = ("reader", open ? true : nil)
        case .translate: kind = "translate"
        // The developer bar's are `init(developer:)`'s.
        default: kind = "none"
        }
    }
}
