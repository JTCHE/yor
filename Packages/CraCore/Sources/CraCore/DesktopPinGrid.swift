import Foundation

/// The pinned extensions' grid over the favorites on Windows and Linux, for the interface to lay out [PinnedExtensionGrid].
public struct DesktopPinGrid: Codable, Equatable, Sendable {
    public var columns: Int
    /// Between two cells, across and down, and an icon's side.
    public var gap, icon: Double

    /// nil while they all fit in the address's field, which is as wide as the grid: the sidebar less 8 pt on each side.
    public init?(count: Int, sidebarWidth: Double, narrow: Bool) {
        let width = CGFloat(sidebarWidth) - 16
        guard !PinnedExtensionGrid.fitsInURLField(count: count, fieldWidth: width) else { return nil }
        let grid = PinnedExtensionGrid(count: count, width: width, narrow: narrow)
        (columns, gap, icon) = (grid.columns, Double(grid.spacing), Double(PinnedExtensionGrid.iconSize(narrow: narrow)))
    }
}
