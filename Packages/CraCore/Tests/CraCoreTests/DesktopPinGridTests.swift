import Testing
@testable import CraCore

@Suite struct DesktopPinGridTests {
    /// Arc's own numbers (PinnedExtensionGrid): four pins are in the field at 252 pt and in the grid at 245.
    @Test func pinsLeaveTheAddressItsRoom() {
        #expect(DesktopPinGrid(count: 4, sidebarWidth: 252, narrow: false) == nil)
        #expect(DesktopPinGrid(count: 4, sidebarWidth: 245, narrow: false)?.columns == 4)
    }

    @Test func elevenTakeTwoOrThreeRows() {
        let grid = { DesktopPinGrid(count: 11, sidebarWidth: $0, narrow: $1) }
        #expect(grid(200, false)?.columns == 4 && grid(240, false)?.columns == 6)
        #expect(grid(240, false)?.gap == 8 && grid(240, false)?.icon == 18)
        #expect(grid(165, true)?.gap == 3 && grid(165, true)?.icon == 16)
    }
}
