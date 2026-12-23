@testable import CraCore
import Foundation
import Testing

@Suite struct DesktopMediaTests {
    private static let root = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    @Test func screenshotsAreTheSystemsFolderOrTheDesktop() {
        let pictures = URL(fileURLWithPath: "/home/me/Pictures", isDirectory: true), desktop = URL(fileURLWithPath: "/home/me/Desktop", isDirectory: true)
        #expect(DesktopMedia.screenshots(pictures: pictures, desktop: desktop) { $0 == "/home/me/Pictures/Screenshots" }?.path == "/home/me/Pictures/Screenshots")
        #expect(DesktopMedia.screenshots(pictures: pictures, desktop: desktop) { _ in false } == desktop)
        #expect(DesktopMedia.screenshots(pictures: nil, desktop: nil) { _ in true } == nil)
    }

    @Test func aFilesMenuHasNoneOfApples() {
        #expect(DesktopMedia.menu(isVideo: false, windows: false).map { $0.map(\.title) } == [["Copy Image"], ["Show in Folder"], ["Hide from Cra"]])
        #expect(DesktopMedia.menu(isVideo: true, windows: true).map { $0.map(\.title) } == [["Copy Video"], ["Show in Explorer"], ["Hide from Cra"]])
    }

    @Test func foldersAreTickedOneByOne() {
        var settings = AppSettings()
        #expect(DesktopMedia.folders(settings).map(\.title) == ["Documents", "Desktop", "Screenshots", "Cra Captures", "Downloads"])
        #expect(DesktopMedia.folders(settings).allSatisfy { $0.on })
        DesktopMedia.toggle(.desktop, in: &settings)
        #expect(DesktopMedia.folders(settings).map(\.on) == [true, false, true, true, true])
        DesktopMedia.toggle(.desktop, in: &settings)
        #expect(DesktopMedia.folders(settings).allSatisfy { $0.on })
    }

    @Test func emptyWordsAreTheMacs() throws {
        #expect(DesktopMedia.empty(scanned: [], query: " ") == ("Nothing here yet!", "Screenshots, pictures and videos in the folders you show appear here."))
        #expect(DesktopMedia.empty(scanned: [], query: "cat") == ("No matches", nil))
        let mac = try String(contentsOf: Self.root.appending(path: "Sources/Cra/UI/Sidebar/LibraryView.swift"), encoding: .utf8)
        #expect(mac.contains("\"Screenshots, pictures and videos in the folders you show appear here.\""))
    }

    @Test func aFolderIsReadOnceAndItsFilesAlone() throws {
        let files = FileManager.default, folder = files.temporaryDirectory.appendingPathComponent("cra-media-\(UUID())", isDirectory: true)
        defer { try? files.removeItem(at: folder) }
        try files.createDirectory(at: folder.appendingPathComponent("folder.png"), withIntermediateDirectories: true)
        for (i, name) in ["old.png", "new.MP4", "notes.txt", ".hidden.png", "away.jpg"].enumerated() {
            let file = folder.appendingPathComponent(name)
            try Data([1]).write(to: file)
            try files.setAttributes([.modificationDate: Date(timeIntervalSince1970: 1000 + Double(i))], ofItemAtPath: file.path)
        }
        try? files.createSymbolicLink(at: folder.appendingPathComponent("link.png"), withDestinationURL: folder.appendingPathComponent("old.png"))
        let hidden: Set = [folder.appendingPathComponent("away.jpg").path]
        #expect(DesktopMedia.newest(in: [folder, folder], hidden: hidden).map(\.name) == ["new.MP4", "old.png"])
        #expect(DesktopMedia.newest(in: [folder], query: "OLD", hidden: hidden).map(\.name) == ["old.png"])
        #expect(DesktopMedia.newest(in: [folder.appendingPathComponent("gone")]).isEmpty)
        #expect(DesktopMedia.shown(DesktopMedia.newest(in: [folder]), query: "", hidden: Array(hidden)).map(\.name) == ["new.MP4", "old.png"])
    }

    @Test func theInterfaceHasTheMacsMeasures() throws {
        let file = Self.root.appending(path: "desktop/ui/src/media.json")
        if ProcessInfo.processInfo.environment["CRA_UPDATE_LOOK"] != nil { try DesktopMedia.json.write(to: file, atomically: true, encoding: .utf8) }
        #expect(try String(contentsOf: file, encoding: .utf8) == DesktopMedia.json)
        let mac = try String(contentsOf: Self.root.appending(path: "Sources/Cra/UI/Sidebar/LibraryMedia.swift"), encoding: .utf8), grid = DesktopMedia.Grid()
        for (name, value) in [("gap", grid.gap), ("inset", grid.inset), ("rowGap", grid.rowGap), ("bottomPadding", grid.bottomPadding), ("viewportOffset", grid.viewportOffset), ("tile", grid.tile),
                              ("padding", grid.padding), ("frame", grid.frame), ("rimRadius", grid.rimRadius), ("hoverScale", grid.hoverScale)] {
            #expect(mac.contains("static let \(name): CGFloat = \(value == value.rounded() ? String(Int(value)) : String(value))\n"), "\(name)")
        }
    }
}
