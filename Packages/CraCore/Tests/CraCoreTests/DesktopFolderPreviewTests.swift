import Foundation
import Testing
@testable import CraCore

struct DesktopFolderPreviewTests {
    private let now = Date(timeIntervalSince1970: 1_790_000_000)
    private func tab(_ title: String, _ ago: TimeInterval) -> SidebarItem {
        var data = TabData(url: "https://\(title).test/", title: title)
        data.timeLastActiveAt = now.addingTimeInterval(-ago)
        return SidebarItem(id: UUID(), parentID: nil, title: nil, children: [], isUnread: false, createdAt: now, data: .tab(data))
    }

    /// FolderPreviewController.items and FolderPreviewMetrics.height.
    @Test func theLastUsedFirst() throws {
        let folder = SidebarItem.folder("Pond", parent: nil), old = tab("old", 7200), new = tab("new", 60)
        let shown = try #require(DesktopFolderPreview(folder: folder, expanded: false, items: [old, new], cards: false, now: now))
        #expect(shown.title == "Pond" && shown.tabs == [.init(id: new.id, age: "1 minute ago"), .init(id: old.id, age: "2 hours ago")])
        #expect(!shown.adds && shown.height == 143)
        #expect(DesktopFolderPreview(folder: folder, expanded: false, items: (0..<9).map { tab("\($0)", 0) }, cards: false, now: now)?.height == 320)
        #expect(DesktopFolderPreview(folder: folder, expanded: true, items: [old], cards: false) == nil)
        #expect(DesktopFolderPreview(folder: folder, expanded: false, items: [], cards: false) == nil)
        #expect(DesktopFolderPreview(folder: old, expanded: false, items: [new], cards: false) == nil)
    }

    @Test(.bug("https://github.com/crabrowser/cra/issues/2488")) func aSplitIsOneRow() throws {
        let folder = SidebarItem.folder("Pond", parent: nil), mail = tab("Mail", 60), docs = tab("Docs", 7200), chat = tab("Chat", 0)
        var pair = SidebarItem(id: UUID(), parentID: folder.id, title: nil, children: [docs.id, chat.id], isUnread: false, createdAt: now, data: .split(.init()))
        let shown = { DesktopFolderPreview(folder: folder, expanded: false, items: [mail, docs, chat], cards: false, now: now) { [docs.id, chat.id].contains($0) ? pair : nil } }
        let rows = try #require(shown())
        #expect(rows.tabs.map(\.id) == [pair.id, mail.id] && rows.height == 143 && rows.tabs[1].split == nil && rows.tabs[0].age == "Just now")
        #expect(rows.tabs[0].split == .init(panes: [docs.id, chat.id], titles: ["Docs", "Chat"], name: nil, tip: "Docs\nChat", opens: docs.id))
        pair.title = "Work"
        #expect(shown()?.tabs[0].split?.titles == ["Work"])
    }

    /// PageTint: the page's colour exactly, light or dark whatever View ▸ Appearance says, and the space's own without one.
    @Test func theSidebarFollowsThePage() {
        let space = SpaceTheme(colors: ["#7AA982"], intensity: 0.6, noise: 0, appearance: "auto")
        let light = DesktopPalette(theme: space, pageColor: "#F6F8FA", systemDark: true, forcedDark: true)
        #expect(!light.dark && light.ground.contains("rgb(246 248 250)") && !light.ground.contains("rgb(245"))
        #expect(DesktopPalette(theme: space, pageColor: "#0D1117", systemDark: false).dark)
        #expect(DesktopPalette(theme: space, pageColor: nil, systemDark: true).ground == DesktopPalette(theme: space, systemDark: true).ground)
    }

    @Test(arguments: [(59, "Just now"), (3599, "59 minutes ago"), (54_000, "15 hours ago"), (86_400, "1 day ago"), (86_400 * 8, "1 week ago"), (86_400 * 70, "2 months ago"), (86_400 * 800, "2 years ago")])
    func ages(seconds: Int, words: String) {
        #expect(DesktopFolderPreview.age(of: now.addingTimeInterval(-Double(seconds)), now: now) == words)
    }
}
