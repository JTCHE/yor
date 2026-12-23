import CraCore
import Foundation
import Testing

@Suite struct DesktopLiveFolderTests {
    private typealias Item = DesktopLiveFolder.Item

    private func presentation() throws -> LiveFolderPluginPresentation {
        try JSONDecoder().decode(LiveFolderPluginPresentation.self, from: Data("""
        {"folderTitle": "Pull Requests", "menuTitle": "GitHub", "icon": "icon.svg", "statusMessages": {}, "defaultRefreshInterval": 900, "refreshIntervals": [300, 900],
         "filters": [{"id": "mine", "title": "Mine", "enabledByDefault": true}, {"id": "review", "title": "To Review", "enabledByDefault": false}],
         "optionGroups": [{"id": "limit", "title": "Limit", "choices": [{"id": "5", "title": "5 items"}, {"id": "25", "title": "25 items", "enabledByDefault": true}]}],
         "groups": {"title": "Repositories", "description": "Where they come from"}, "signInSwitch": {"title": "Single Sign-On", "item": "Required", "note": "Why"}}
        """.utf8))
    }

    private func live(_ change: (inout LiveFolderData) -> Void = { _ in }) -> LiveFolderData {
        var live = LiveFolderData()
        live.plugin = .init(id: "cra.github", settings: [:], filters: ["mine"], sessionOrigins: [])
        live.plugin?.signIn = .init(title: "Sign in to GitHub", url: "https://github.com/login")
        change(&live)
        return live
    }

    private func menu(_ live: LiveFolderData, refreshing: Bool = false, repositories: [String] = []) throws -> [[Item]] {
        DesktopLiveFolder.menu(live, presentation: try presentation(), refreshing: refreshing, updated: "Updated just now", repositories: repositories, defaultInterval: 120)
    }

    @Test func menuHasTheMacsRowsInItsOrder() throws {
        let menu = try menu(live { $0.plugin?.detailLabel = "github.com"; $0.filter.setRepository("a/b", hidden: true) }, repositories: ["a/b", "c/d"])
        #expect(menu == [
            [.note("Updated just now"), .note("github.com"),
             Item("Fetch Interval", under: [[Item("5 minutes", .interval, value: "300.0"), Item("15 minutes", .interval, value: "900.0", on: true)]]), Item("Refresh", .refresh)],
            [Item("Mine", .filter, name: "mine", on: true), Item("To Review", .filter, name: "review")],
            [Item("Limit", under: [[Item("5 items", .option, name: "limit", value: "5"), Item("25 items", .option, name: "limit", value: "25", on: true)]])],
            [Item("Repositories", under: [[.note("Where they come from")], [Item("a/b", .repository, name: "a/b"), Item("c/d", .repository, name: "c/d", on: true)]])],
        ])
    }

    @Test func menuOfNoPluginOnlyRefreshes() {
        #expect(DesktopLiveFolder.menu(LiveFolderData(), presentation: nil, refreshing: true, updated: "", repositories: ["a/b"], defaultInterval: 120)
            == [[.note("Updating…"), Item("Refresh", .refresh)]])
    }

    @Test func signingInIsOfferedLast() throws {
        #expect(try menu(live { $0.lastError = .notSignedIn }).last == [Item("Sign in to GitHub", .open, value: "https://github.com/login")])
        #expect(try menu(live { $0.lastError = .network }).last?.first?.title == "Limit")
        let held = live {
            $0.plugin?.snapshot = .init(items: [], actions: [.init(title: "Acme", url: "https://github.com/orgs/acme/sso")])
            $0.plugin?.snapshot?.warning = "Login with SSO to unlock this folder"
            $0.plugin?.snapshot?.actionMessage = "Some need SSO"
        }
        #expect(try menu(held).suffix(2) == [
            [Item("Single Sign-On", under: [[.note("Why"), Item("Required", .signInRequired, on: true)]])],
            [.note("Some need SSO"), Item("Acme", .open, value: "https://github.com/orgs/acme/sso")],
        ])
        var off = held
        off.plugin?.signInRequired = false
        #expect(try menu(off).last == [Item("Single Sign-On", under: [[.note("Why"), Item("Required", .signInRequired)]])])
    }

    @Test func anEmptyFolderSaysWhy() {
        let status = { DesktopLiveFolder.status($0, hasTabs: false) }
        let texts = live { $0.plugin?.signInWarning = "Sign back in"; $0.plugin?.failureText = "Can't read"; $0.plugin?.failureURL = "https://a.b"; $0.plugin?.emptyText = "Nothing new" }
        #expect(status(texts) == nil, "not read yet")
        var now = texts
        now.lastFetch = Date(timeIntervalSince1970: 0)
        #expect(status(now) == .init(text: "Nothing new"))
        #expect(DesktopLiveFolder.status(now, hasTabs: true) == nil)
        now.lastError = .network
        #expect(status(now) == .init(text: "Can't read", url: "https://a.b"))
        now.lastError = .notSignedIn
        #expect(status(now) == .init(text: "Sign back in", url: "https://github.com/login"))
        now.lastError = nil
        now.plugin?.snapshot = .init(items: [], actions: [.init(title: "Acme", url: "https://sso")])
        now.plugin?.snapshot?.warning = "Login with SSO"
        #expect(status(now) == .init(text: "Login with SSO", url: "https://sso"))
        #expect(status(LiveFolderData()) == nil)
    }

    @Test func aSpaceListsTheKindsByName() {
        let (rss, b, a) = (UUID(), UUID(), UUID())
        let kinds = [DesktopLiveFolder.Kind(id: "cra.rss", name: "RSS Feed", asks: true, folders: [(b, "b.org"), (a, "a.org")]),
                     .init(id: "cra.github", name: "GitHub", asks: false, folders: [(rss, nil)]), .init(id: "cra.documents", name: "Documents", asks: false, folders: [])]
        #expect(DesktopLiveFolder.kinds(kinds, standalone: false) == [
            Item("Documents", .add, name: "cra.documents"), Item("GitHub", .delete, id: rss, on: true),
            Item("a.org", .delete, id: a, on: true), Item("b.org", .delete, id: b, on: true), Item("RSS Feed…", .add, name: "cra.rss"),
        ])
        #expect(DesktopLiveFolder.kinds([kinds[2]], standalone: true) == [Item("Documents", .add, name: "cra.documents", off: true)])
    }

    @Test func linksAreAMarkdownList() {
        #expect(DesktopLiveFolder.markdown([("One", "https://a.b/1"), ("Two", "https://a.b/2")]) == "- [One](https://a.b/1)\n- [Two](https://a.b/2)")
    }

    @Test func dialogsAreTheMacs() throws {
        #expect(DesktopDialog.deleteLiveFolder(nil).title == "Delete your Pull Requests Live Folder?")
        let setup = try JSONDecoder().decode(LiveFolderPluginPresentation.Setup.self, from: Data("""
        {"key": "feed", "title": "Add", "message": "Where?", "placeholder": "https://example.com", "defaultValue": "", "invalidTitle": "No", "invalidMessage": "Why"}
        """.utf8))
        let look = DesktopDialog.addLiveFolder(setup).look(held: false)
        #expect(look.input == "" && look.placeholder == "https://example.com" && look.width == 496 && look.outset == 0 && look.buttons.map(\.title) == ["Cancel", "Add Folder"])
        #expect(DesktopDialog.liveFolderAddress(refusedBy: setup).title == "No" && DesktopDialog.liveFolderFailed("x").message == "x")
    }

    /// What a plugin may ask for, on the Mac as here.
    @Test func sessionRequestsAreHeldToTheOrigins() throws {
        var session = LiveFolderPluginSession(origins: [try LiveFolderSessionOrigin("https://a.b")])
        #expect(try session.request(#"{"url": "https://a.b/x", "headers": {"Accept": "text/html"}}"#).url == "https://a.b/x")
        for refused in [nil, "{", #"{"url": "https://c.d/"}"#, #"{"url": "http://a.b/"}"#, #"{"url": "https://a.b/", "headers": {"Cookie": "a"}}"#, #"{"url": "https://a.b/", "headers": {"X": "a\nb"}}"#] {
            #expect(throws: (any Error).self) { try session.request(refused) }
        }
        #expect(throws: LiveFolderPluginError.self) { try session.answer(.init(status: 200, url: "https://c.d/", body: "")) }
        #expect(throws: LiveFolderPluginError.self) { try session.answer(.init(status: 200, url: "https://a.b/", body: String(repeating: "a", count: 4 * 1024 * 1024 + 1))) }
        #expect(try JSONDecoder().decode(LiveFolderPluginResponse.self, from: session.answer(.init(status: 200, url: "https://a.b/", body: "é"))).body == "é")
        for _ in 0..<193 { _ = try session.request(#"{"url": "https://a.b/"}"#) }
        #expect(throws: LiveFolderPluginError.self) { try session.request(#"{"url": "https://a.b/"}"#) }
    }

    /// Only to an address the manifest names, and only JSON (#1918).
    @Test func sessionPostsAreHeldToTheManifest() throws {
        var session = LiveFolderPluginSession(origins: [try LiveFolderSessionOrigin("https://a.b")], posts: ["https://a.b/list"])
        #expect(try session.request(#"{"url": "https://a.b/list", "json": "{\"n\": 1}"}"#).json == #"{"n": 1}"#)
        for refused in [#"{"url": "https://a.b/other", "json": "{}"}"#, #"{"url": "https://a.b/list", "json": "{"}"#,
                        #"{"url": "https://a.b/list", "json": "{}", "headers": {"Content-Type": "text/html"}}"#] {
            #expect(throws: LiveFolderPluginError.self) { try session.request(refused) }
        }
    }
}
