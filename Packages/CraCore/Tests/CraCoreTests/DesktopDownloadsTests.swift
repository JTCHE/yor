@testable import CraCore
import Foundation
import Testing

@Suite struct DesktopDownloadsTests {
    private let start = Date(timeIntervalSince1970: 1_800_000_000)
    private func report(_ id: UInt32, _ state: DesktopDownloads.Report.State, _ received: Int64 = 0, name: String = "a.zip") -> DesktopDownloads.Report {
        .init(id: id, state: state, name: name, path: "/d/" + name, url: "https://cdn.example.com/" + name, received: received, total: 4_000_000)
    }

    @Test func aDownloadRunsPausesAndLands() {
        var all = DesktopDownloads()
        var saved = all.report(report(1, .running), now: start)
        saved = all.report(report(1, .running, 1_000_000), now: start + 1) || saved
        #expect(!saved)
        #expect(all.progress == 0.25)
        let row = all.listed { _ in true }[0]
        #expect(all.line(row, now: start + 1) == "1.0/4.0 MB · 3s")
        #expect(all.menu(for: row, windows: false) { _ in true }.map { $0.map(\.title) } == [["Show in Folder"], ["Pause Download", "Cancel Download"]])
        _ = all.report(report(1, .paused, 1_000_000), now: start + 2)
        #expect(all.line(all.listed { _ in true }[0], now: start + 2) == "Paused")
        saved = all.report(report(1, .complete, 4_000_000), now: start + 5)
        #expect(saved && all.live.isEmpty && all.progress == nil)
        let done = all.listed { _ in true }[0]
        #expect(done.name == "a.zip")
        #expect(all.line(done, now: start + 59) == "54 seconds ago")
        #expect(all.menu(for: done, windows: true) { _ in true }.map { $0.map(\.title) }
            == [["Open Zip Archive", "Copy Zip Archive", "Show in Explorer", "Rename…"], ["Hide from Cra", "Move to Recycle Bin"]])
        #expect(all.listed { _ in false }.isEmpty)
    }

    @Test func aPageOrALinkOpensInCraNotInTheDefaultBrowser() {
        #expect(DesktopDownloads.opening("C:/Users/ada/Downloads/my page.HTML", windows: true) == .tab("file:///C:/Users/ada/Downloads/my%20page.HTML"))
        #expect(DesktopDownloads.opening("/home/ada/a#b.mhtml", windows: false) == .tab("file:///home/ada/a%23b.mhtml"))
        #expect(DesktopDownloads.opening("C:/d/Site.url", windows: true) == .link)
        for name in ["a.zip", "a.pdf", "setup.exe", "html", "folder"] { #expect(DesktopDownloads.opening("/d/" + name) == .system) }
        #expect(DesktopDownloads.address(inLink: Data("[{000214A0}]\r\nProp3=19,2\r\n[InternetShortcut]\r\nIDList=\r\nURL=https://example.com/a?b=c\r\n".utf8)) == "https://example.com/a?b=c")
        #expect(DesktopDownloads.address(inLink: Data("[InternetShortcut]\nURL=steam://run/1\n".utf8)) == nil)
        #expect(DesktopDownloads.address(inLink: Data([0xFF, 0x00])) == nil)
    }

    @Test func cancelledFailedAndRemoved() {
        var all = DesktopDownloads()
        _ = all.report(report(1, .cancelled), now: start)
        _ = all.report(report(2, .failed), now: start + 1)
        #expect(all.listed { _ in true }.map { all.line($0, now: start) } == ["Cancelled · from example.com", "Failed to Download"])
        #expect(all.progress == nil)
        all.removed(1)
        #expect(all.live.map(\.id) == [2])
    }

    @Test func aRiskyFileIsKeptOrCancelled() {
        var all = DesktopDownloads()
        _ = all.report(report(1, .dangerous, name: "setup.exe"), now: start)
        let row = all.listed { _ in true }[0]
        #expect(all.line(row, now: start) == "This file may be harmful")
        #expect(all.menu(for: row, windows: false) { _ in true }.map { $0.map(\.action) } == [["keep", "cancel"]])
        _ = all.report(report(1, .running, name: "setup.exe"), now: start)
        #expect(all.held.isEmpty)
    }

    @Test func theFolderJoinsAndHidingTakesAFileOffIt() {
        var all = DesktopDownloads(entries: [.init(id: UUID(), path: "/d/a.zip", date: start)])
        all.folder = DownloadsFolderFeed.entries([.init(path: "/d/a.zip", date: start), .init(path: "/d/b.txt", date: start + 1)])
        let rows = all.listed { _ in true }
        #expect(rows.map(\.name) == ["a.zip", "b.txt"])
        let hidden = all.hide(rows[0], downloadsFolder: "/d")
        #expect(hidden == "/d/a.zip" && all.listed { _ in true }.map(\.name) == ["b.txt"])
        var elsewhere = DesktopDownloads(entries: [.init(id: UUID(), path: "/x/a.zip", date: start)])
        let stays = elsewhere.hide(elsewhere.listed { _ in true }[0], downloadsFolder: "/d")
        #expect(stays == nil && elsewhere.entries.isEmpty)
    }

    @Test func aFreshScreenshotIsInTheListUntilItIsHidden() {
        var all = DesktopDownloads(entries: [.init(id: UUID(), path: "/d/a.zip", date: start)])
        all.screenshots = ScreenshotFeed.entries([.init(path: "/p/Shot.png", date: start + 5), .init(path: "/p/old.png", date: start - 90_000)],
                                                 enabled: true, hidden: [], downloads: all.entries, now: start + 10)
        all.folder = [.init(id: UUID(), path: "/p/Shot.png", date: start + 5)]
        let rows = all.listed { _ in true }
        #expect(rows.map(\.name) == ["a.zip", "Shot.png"])
        // Wherever its folder is, it stays away once hidden.
        let hidden = all.hide(rows[1], downloadsFolder: "/d")
        #expect(hidden == "/p/Shot.png" && all.listed { _ in true }.map(\.name) == ["a.zip"])
    }

    @Test func aFileIsRenamedAndItsRowsFollow() {
        let name = { (typed: String, windows: Bool) in DesktopDownloads.newName(typed, for: "cra.tar.gz", windows: windows) }
        #expect(name(" notes ", false) == "notes.gz" && name("notes.GZ", false) == "notes.gz" && name("a/b:c", false) == "a-b:c.gz" && name("a/b:c?", true) == "a-b-c-.gz")
        #expect(name("cra.tar", false) == nil && name("  ", false) == nil && name("a\nb", false) == "a-b.gz")
        #expect(DesktopDownloads.newName("..", for: "Makefile", windows: false) == nil && DesktopDownloads.newName("a. .", for: "Makefile", windows: true) == "a")
        var all = DesktopDownloads()
        _ = all.report(report(1, .complete), now: start)
        all.folder = [.init(id: UUID(), path: "/d/a.zip", date: start)]
        let there = DesktopDownloads.Renamed(from: "/d/a.zip", to: "/d/b.zip")
        all.renamed(there)
        #expect(all.listed { $0 == "/d/b.zip" }.map(\.name) == ["b.zip"] && all.origins == ["/d/b.zip": "https://cdn.example.com/a.zip"])
        all.renamed(.init(from: there.to, to: there.from))
        #expect(all.entries.map(\.path) == ["/d/a.zip"] && all.folder.map(\.path) == ["/d/a.zip"])
    }

    @Test func onlyPicturesHaveTheirThumbnail() {
        var all = DesktopDownloads()
        for (n, name) in ["a.zip", "b.PNG", "c.mp4"].enumerated() { _ = all.report(report(UInt32(n), .complete, name: name), now: start + Double(n)) }
        _ = all.report(report(9, .running, name: "d.png"), now: start)
        #expect(DesktopDownloads.pictures(all.listed { _ in true }) == ["/d/b.PNG"])
    }

    @Test func kindsByExtension() {
        #expect(DownloadMenu.Kind.named("Photo.JPG") == .image)
        #expect(DownloadMenu.Kind.named("a.tar.gz") == .archive)
        #expect(DownloadMenu.Kind.named("notes.txt") == nil)
    }

    #if !os(Windows)
    @Test func theTrashKeepsWhereAFileWas() throws {
        let fm = FileManager.default, root = fm.temporaryDirectory.appending(path: "trash-\(UUID().uuidString)").path
        defer { try? fm.removeItem(atPath: root) }
        try fm.createDirectory(atPath: root + "/d", withIntermediateDirectories: true)
        let utc = try #require(TimeZone(identifier: "UTC"))
        for text in ["one", "two"] {
            try Data(text.utf8).write(to: URL(fileURLWithPath: root + "/d/é a.txt"))
            try XDGTrash.move(root + "/d/é a.txt", dataHome: root + "/data", now: start, timeZone: utc)
        }
        #expect(!fm.fileExists(atPath: root + "/d/é a.txt"))
        #expect(try String(contentsOfFile: root + "/data/Trash/files/é a.txt", encoding: .utf8) == "one")
        #expect(try String(contentsOfFile: root + "/data/Trash/files/é a.2.txt", encoding: .utf8) == "two")
        #expect(try String(contentsOfFile: root + "/data/Trash/info/é a.2.txt.trashinfo", encoding: .utf8)
            == "[Trash Info]\nPath=\(root)/d/%C3%A9%20a.txt\nDeletionDate=2027-01-15T08:00:00\n")
        #expect(throws: (any Error).self) { try XDGTrash.move(root + "/d/none", dataHome: root + "/data") }
        #expect(!fm.fileExists(atPath: root + "/data/Trash/info/none.trashinfo"))
    }
    #endif
}
