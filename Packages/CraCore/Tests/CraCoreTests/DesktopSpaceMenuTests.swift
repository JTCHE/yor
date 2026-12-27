import CraCore
import Testing

struct DesktopSpaceMenuTests {
    private func rows(_ place: DesktopSpaceMenu.Place, spaces: Int = 3, incognito: Bool = false, hidden: Bool = false, containers: Bool = false) -> [[String]] {
        DesktopSpaceMenu.sections(spaceCount: spaces, incognito: incognito, headerHidden: hidden, containers: containers, at: place)
    }

    /// The Mac's rows in the Mac's order.
    @Test func theRowsAreTheMacs() {
        let look = ["changeIcon", "rename", "editTheme", "setProfile", "searchEngine"]
        #expect(rows(.header) == [look, ["newFolder", "liveFolders"], ["export"], ["manageSpaces"], ["delete"]])
        #expect(rows(.dock) == rows(.header) && rows(.list) == rows(.header))
        #expect(rows(.library) == [look, ["newFolder", "liveFolders"], ["export"], ["delete"]])
        #expect(rows(.header, spaces: 1)[3] == ["manageSpaces", "hideSpaceHeader"])
        #expect(rows(.list, hidden: true)[0].first == "rename" && rows(.list, hidden: true)[3] == ["manageSpaces", "showSpaceHeader"])
        #expect(rows(.dock, containers: true)[0] == ["changeIcon", "rename", "editTheme", "setProfile", "defaultContainer", "searchEngine"])
        #expect(rows(.header, incognito: true) == [["changeIcon", "rename", "editTheme", "searchEngine"], ["newFolder"]])
    }

    @Test func everyRowCanBePressed() {
        for place in DesktopSpaceMenu.Place.allCases {
            for row in (rows(place, spaces: 1, containers: true) + rows(place, hidden: true)).joined() {
                // Its rows are the live folders' own (DesktopLiveFolder.kinds).
                if row == "liveFolders" { continue }
                #expect(DesktopSpaceMenu.Press("\(place).\(row)").map { "\($0.item)" } == row, "\(place) \(row)")
            }
        }
        for wrong in ["rename", "dock.", "dock.nonsense", "nowhere.rename", "dock.rename.x", "dock.liveFolders"] { #expect(DesktopSpaceMenu.Press(wrong) == nil) }
    }

    /// A space locked on a Mac: its menu opens it and takes the lock off, and nothing that touches its tabs is offered until then.
    @Test func aLockedSpaceCanBeOpened() {
        for place in DesktopSpaceMenu.Place.allCases {
            let rows = { (lock: SpaceLock.State) in DesktopSpaceMenu.sections(spaceCount: 2, incognito: false, headerHidden: false, lock: lock, at: place).flatMap { $0 } }
            #expect(rows(.locked).filter { ["unlock", "removeLock"].contains($0) } == ["unlock", "removeLock"], "\(place)")
            #expect(Set(rows(.locked)).isDisjoint(with: ["newFolder", "liveFolders", "export", "delete", "setProfile"]), "\(place)")
            #expect(rows(.open).contains("lockNow") && rows(.open).contains("removeLock") && !rows(.open).contains("unlock"), "\(place)")
            for row in ["unlock", "removeLock", "lockNow"] { #expect(DesktopSpaceMenu.Press("\(place).\(row)").map { "\($0.item)" } == row) }
        }
    }

    /// From the dock on another space, what shows in its sidebar opens it first.
    @Test func theDockOpensTheSpaceFirst() throws {
        let press = { (name: String) in try #require(DesktopSpaceMenu.Press(name)) }
        #expect(try press("dock.rename").opensSpaceFirst(spaceIsOpen: false) && !press("dock.rename").opensSpaceFirst(spaceIsOpen: true))
        #expect(try !press("dock.export").opensSpaceFirst(spaceIsOpen: false) && !press("library.rename").opensSpaceFirst(spaceIsOpen: false))
        #expect(DesktopSpaceMenu.Place.allCases.filter(\.renamesInPlace) == [.header])
    }

    /// MainWindowController.showRenameSpaceDialog.
    @Test func renamingAsksInTheMacsDialog() {
        let dialog = DesktopDialog.renameSpace("Work")
        let look = dialog.look(held: false)
        #expect(look.title == "Rename “Work”" && look.icon == .none && look.input == "Work" && look.spacing == [54.5, 16, 24, 21.5])
        #expect(look.buttons.map(\.title) == ["Cancel", "Rename"])
        #expect(!dialog.takes(0, input: "", held: false) && dialog.takes(0, input: "Home", held: false))
    }
}
