@testable import CraCore
import Foundation
import Testing

@Suite struct DesktopSplitTests {
    private let a = UUID(), b = UUID(), c = UUID(), d = UUID()
    private func split(_ ids: [UUID], _ change: (inout DesktopSplit) -> Void = { _ in }) -> DesktopSplit {
        var it = DesktopSplit(ids: ids, data: SplitData(), area: CGSize(width: 1010, height: 610))
        change(&it)
        return it
    }

    @Test func panesSideBySideWithArcsGap() {
        let it = split([a, b])
        #expect(it.frames == [a: .init(x: 0, y: 0, width: 500, height: 610), b: .init(x: 510, y: 0, width: 500, height: 610)])
        #expect(it.dividers == [.init(frame: .init(x: 500, y: 0, width: 10, height: 610), sideways: true)])
        #expect(split([a]).frames == [a: .init(x: 0, y: 0, width: 1010, height: 610)])
    }

    /// The first pane of a stacked split is on top: y goes down here.
    @Test func stackedPanesGoDown() {
        let it = split([a, b]) { $0.data.orientation = .vertical }
        #expect(it.frames[a] == .init(x: 0, y: 0, width: 1010, height: 300))
        #expect(it.frames[b] == .init(x: 0, y: 310, width: 1010, height: 300))
        #expect(it.dividers.map(\.sideways) == [false])
    }

    @Test func aDividerMovesSnapsAndEvens() throws {
        var it = split([a, b])
        let moved = try #require(it.dragging(0, by: 100))
        #expect(!moved.snapped)
        it.data = moved.data
        #expect(it.frames[a]?.width == 600)
        #expect(try #require(it.dragging(0, by: -95)).snapped)
        it.data = it.evened
        #expect(it.frames[a]?.width == 500)
        #expect(it.dragging(1, by: 5) == nil)
        // Down makes the top pane of a stacked split taller.
        var down = split([a, b]) { $0.data.orientation = .vertical }
        down.data = try #require(down.dragging(0, by: 50)).data
        #expect(down.frames[a]?.height == 350)
    }

    @Test func theGridAndTheStacksHaveTheirOwnDividers() throws {
        var grid = split([a, b, c, d]) { $0.grid = true }
        #expect(grid.showsGrid && !grid.canStack)
        #expect(grid.frames[d] == .init(x: 510, y: 310, width: 500, height: 300))
        let sideways = grid.dividers.firstIndex(where: \.sideways) ?? -1
        grid.data = try #require(grid.dragging(sideways, by: 60)).data
        #expect(grid.frames[c]?.width == 560)
        #expect(grid.evened.grid == nil)

        var stacks = split([a, b, c]) { $0.data.stacks = SplitLayoutPreset.mainLeft.stacks([a, b, c]) }
        #expect(stacks.lines == [[a], [b, c]])
        #expect(stacks.frames[c] == .init(x: 510, y: 310, width: 500, height: 300))
        let between = stacks.dividers.firstIndex { !$0.sideways } ?? -1
        stacks.data = try #require(stacks.dragging(between, by: 40)).data
        #expect(stacks.frames[b]?.height == 340)
        stacks.stacking = false
        #expect(stacks.lines == nil && stacks.frames[c]?.height == 610)
    }

    @Test func aTabOverThePanesOpensItsRoom() {
        var it = split([a])
        #expect(it.proposal(x: 10, y: 300, sidebarSide: true) == nil)
        it.drop = it.proposal(x: 1000, y: 300, sidebarSide: true)
        #expect(it.drop == .insert(.init(index: 1, orientation: .horizontal)))
        #expect(it.frames[DesktopSplit.regionID] == .init(x: 510, y: 0, width: 500, height: 610))
        #expect(it.dividers.isEmpty)
        // The bottom edge is y's far end here.
        #expect(split([a]).proposal(x: 500, y: 600, sidebarSide: true) == .insert(.init(index: 1, orientation: .vertical)))
        #expect(split([a, b]).proposal(x: 250, y: 600, sidebarSide: false) == .stack(.init(index: 0, after: true)))
        var over = split([a, b])
        over.drop = over.proposal(x: 250, y: 300, sidebarSide: false)
        #expect(over.drop == .replace(index: 0))
        #expect(over.dividers.count == 1 && over.frames[DesktopSplit.regionID] == nil)
    }

    @Test func thePaneOnASideAndUnderThePointer() {
        let it = split([a, b]) { $0.data.orientation = .vertical }
        #expect(it.neighbor(of: a, .down, recent: []) == b)
        #expect(it.neighbor(of: a, .up, recent: []) == nil)
        #expect(it.swapTarget(of: a, x: 20, y: 600) == b)
        #expect(it.swapTarget(of: a, x: 20, y: 20) == nil)
    }

    @Test func anUnfocusedPanesBarHoldsBackAllButTheEssentials() {
        let address = ToolbarAddressText(host: "crabrowser.app")
        let bar = DesktopPaneBar(empty: false, inSplit: true, sidebarVisible: true, focused: false, back: true, pinned: ["x"], address: address, colour: "#101010")
        #expect(bar.left.map(\.kind) == ["back", "forward", "reload"])
        #expect(bar.left.map(\.onHover) == [false, false, true])
        #expect(bar.left.map(\.enabled) == [true, false, true])
        #expect(bar.right.map(\.kind) == ["extension", "sites", "options", "close"])
        #expect(bar.right.map(\.onHover) == [true, true, true, false])
        #expect(bar.right[0].id == "x")
        #expect(bar.fill == "#101010" && bar.ink == "#E4E0D4" && bar.hover == "rgb(255 255 255 / 0.1)" && bar.rule == nil)

        let focused = DesktopPaneBar(empty: false, inSplit: true, sidebarVisible: true, focused: true, address: address)
        #expect(!focused.left.contains(where: \.onHover) && !focused.right.contains(where: \.onHover))
        #expect(focused.fill == "#FFFFFF" && focused.rule == "rgb(0 0 0 / 0.05)" && focused.host == "crabrowser.app")

        let alone = DesktopPaneBar(empty: false, inSplit: false, sidebarVisible: false, focused: true, address: address)
        #expect(alone.left.map(\.kind) == ["toggleSidebar", "back", "forward", "reload"])
        #expect(alone.right.map(\.kind) == ["sites", "addSplit"])

        let empty = DesktopPaneBar(empty: true, inSplit: true, sidebarVisible: true, focused: true)
        #expect(empty.left.map(\.kind) == ["back", "forward"] && empty.right.map(\.kind) == ["close"] && empty.fill == nil)
    }
}
