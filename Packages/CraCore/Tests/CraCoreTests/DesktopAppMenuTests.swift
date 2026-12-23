import CraCore
import Testing

@Suite struct DesktopAppMenuTests {
    private func menu(_ title: String, _ groups: [[DesktopAppMenu.Item]] = DesktopAppMenu.groups) -> [[String]] {
        groups.joined().first { $0.title == title }?.under.map { $0.map { $0.title ?? $0.action } } ?? []
    }

    @Test func theAppsOwnCommandsAreInItsMenu() {
        #expect(DesktopAppMenu.groups.map { $0.map { $0.title ?? $0.action } } == [["New Tab", "New Window", "New Incognito Window"], ["Library", "Extensions", "Settings…"], ["shareCra", "setDefaultBrowser", "clearBrowsingData", "importData", "connectAgent", "checkForUpdates"],
                                                                         ["File", "Edit", "View", "Spaces", "Tabs", "Archive", "Window", "Help"], ["Quit Cra"]])
    }

    @Test func theMacsMenusAreUnderIt() {
        #expect(menu("File") == FileMenu.sections && menu("Tabs") == TabsMenu.sections)
        #expect(menu("Edit") == [["Undo", "Redo"], ["Cut", "Copy", "copyURL", "copyURLMarkdown", "copyURLQuote", "pasteAndGo", "Paste", "Paste and Match Style", "Delete", "Select All"], ["Find"]])
        #expect(menu("Extensions") == [["Add Extension…", "Manage Extensions…"]])
        #expect(menu("Window").dropFirst().first == ["openLibrary", "viewDownloads", "viewEasels", "viewMedia", "viewBoosts"])
        #expect(menu("Help").last == ["About Cra"])
        #expect(menu("Window").first == ["stayOnTop", "Minimize Window", "Zoom"])
        #expect(menu("Help").first?.prefix(3) == ["essentialShortcuts", "Cra Help", "Release Notes"])
    }

    @Test func whatTheAppDoesNotHaveIsLeftOutWithItsMenu() {
        let shown = DesktopAppMenu.shown { ["newTab", "print", "viewSource"].contains($0) }
        #expect(menu("File", shown) == [["newTab"], ["print"]])
        #expect(menu("Edit", shown).first == ["Undo", "Redo"] && !shown.joined().contains { $0.title == "Library" })
        #expect(menu("View", shown).first == ["Appearance"] && menu("View", shown).dropFirst() == [["Developer"], ["Enter Full Screen"]])
        #expect(shown.last?.first?.action == DesktopAppMenu.quit)
    }

    @Test func essentialShortcutsAreArcsFive() {
        #expect(EssentialShortcuts.rows.map(\.action) == ["newTab", "recentTab", "copyURL", "addSplitView", "newLittleWindow"])
    }

    @Test func settingsSayHowManyRoutesThereAre() {
        var settings = AppSettings()
        let detail = { DesktopSettings.sections(.behavior, settings).flatMap(\.rows).first { $0.id == "routes" }?.detail ?? "" }
        #expect(detail().hasSuffix(" 1 route set."))
        settings.linkRoutes.append(LinkRoute(text: "a.test"))
        #expect(detail().hasSuffix(" 2 routes set."))
        settings.linkRoutes = []
        #expect(detail().hasSuffix("contains."))
        #expect(DesktopSettings.sections(.commandBar, settings).flatMap(\.rows).last?.button == "Edit…")
    }
}
