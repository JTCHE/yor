import CraCore
import Testing

@Suite struct DesktopAppMenuTests {
    @Test func theAppsOwnCommandsAreInItsMenu() {
        #expect(DesktopAppMenu.groups.map { $0.map(\.title) } == [["New Tab", "New Window", "New Incognito Window"], ["Library", "Extensions", "Settings…"], ["Quit Cra"]])
        #expect(Set(DesktopAppMenu.groups.joined().map(\.action)).count == 7)
    }
}
