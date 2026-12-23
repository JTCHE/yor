#if !os(Windows)
import CraCore
import Foundation
import Testing

/// From Cra's folders to Yor's, on made-up ones.
struct DesktopDataFoldersTests {
    private typealias Folders = DesktopDataFolders
    private let home: String, folders: DesktopDataFolders.Linux
    init() {
        home = FileManager.default.temporaryDirectory.appending(path: "yor-folders-\(UUID())").path
        folders = Folders.linux(home: home, environment: [:])
    }
    private func write(_ path: String, _ text: String) throws {
        try FileManager.default.createDirectory(atPath: (path as NSString).deletingLastPathComponent, withIntermediateDirectories: true)
        try text.write(toFile: path, atomically: true, encoding: .utf8)
    }
    private func read(_ path: String) -> String? { try? String(contentsOfFile: path, encoding: .utf8) }
    private func exists(_ path: String) -> Bool { FileManager.default.fileExists(atPath: path) }
    private func fill() throws {
        try write("\(folders.profile.old)/Chromium/Default/Cookies", "cookies")
        try write("\(folders.support.old)/sidebar.json", "tabs")
        try write("\(folders.cache.old)/Chromium/Default/Cache/1", "cache")
    }
    private func lock(_ profile: String, _ to: String) throws {
        let at = "\(profile)/Chromium/SingletonLock"
        try? FileManager.default.removeItem(atPath: at)
        try FileManager.default.createSymbolicLink(atPath: at, withDestinationPath: to)
    }
    private func settle(alive: Set<Int32> = []) -> (profile: String, support: String) { Folders.settle(folders, computer: "desk", runs: { alive.contains($0) }) }

    @Test func theFoldersAreWhereTheDesktopSays() {
        let own = Folders.linux(home: "/home/ada", environment: ["XDG_CONFIG_HOME": "/c", "XDG_DATA_HOME": "relative", "XDG_CACHE_HOME": ""])
        #expect(own.all == [.init(old: "/c/cra", new: "/c/yor"), .init(old: "/home/ada/.local/share/Cra", new: "/home/ada/.local/share/Yor"), .init(old: "/home/ada/.cache/cra", new: "/home/ada/.cache/yor")])
    }

    @Test func everythingMovesOnceAndSaysFromWhere() throws {
        defer { try? FileManager.default.removeItem(atPath: home) }
        try fill()
        try lock(folders.profile.old, "desk-41")
        for _ in 0..<2 {
            let now = settle()
            #expect(now.profile == folders.profile.new && now.support == folders.support.new)
            #expect(read("\(now.profile)/Chromium/Default/Cookies") == "cookies" && read("\(now.support)/sidebar.json") == "tabs" && read("\(folders.cache.new)/Chromium/Default/Cache/1") == "cache")
            #expect(folders.all.allSatisfy { !exists($0.old) })
            #expect(read("\(now.profile)/\(Folders.trace)")?.contains(folders.profile.old) == true)
        }
    }

    @Test func nothingMovesWhileTheOldBrowserIsOpen() throws {
        defer { try? FileManager.default.removeItem(atPath: home) }
        try fill()
        for held in ["desk-41", "another-computer-9"] {
            try lock(folders.profile.old, held)
            let now = settle(alive: [41])
            #expect(now.profile == folders.profile.old && now.support == folders.support.old && folders.all.allSatisfy { !exists($0.new) }, "\(held)")
        }
        try lock(folders.profile.old, "desk-41")
        #expect(settle().profile == folders.profile.new)
    }

    /// Cut after any of the renames, the next start has every folder and does the others.
    @Test(arguments: 0..<3) func cutHalfwayItGoesOn(done: Int) throws {
        defer { try? FileManager.default.removeItem(atPath: home) }
        try fill()
        try FileManager.default.moveItem(atPath: folders.all[done].old, toPath: folders.all[done].new)
        let now = settle()
        #expect(now.profile == folders.profile.new && now.support == folders.support.new && folders.all.allSatisfy { !exists($0.old) })
        #expect(read("\(now.profile)/Chromium/Default/Cookies") == "cookies" && read("\(now.support)/sidebar.json") == "tabs")
    }

    @Test func withBothThereYorsIsUsedAndCrasIsLeft() throws {
        defer { try? FileManager.default.removeItem(atPath: home) }
        try fill()
        try write("\(folders.support.new)/sidebar.json", "newer")
        #expect(settle().support == folders.support.new)
        #expect(read("\(folders.support.new)/sidebar.json") == "newer" && read("\(folders.support.old)/sidebar.json") == "tabs")
    }

    @Test func anEmptyFolderIsNotInTheWayAndANewPersonHasYors() throws {
        defer { try? FileManager.default.removeItem(atPath: home) }
        #expect(settle().profile == folders.profile.new && !exists(folders.profile.new))
        try fill()
        try FileManager.default.createDirectory(atPath: folders.support.new, withIntermediateDirectories: true)
        #expect(read("\(settle().support)/sidebar.json") == "tabs")
    }

    /// One who keeps their profile on another disk has a link there: the link moves.
    @Test func aLinkToAnotherDiskStaysOne() throws {
        defer { try? FileManager.default.removeItem(atPath: home) }
        try write("\(home)/disk/Chromium/Default/Cookies", "cookies")
        try FileManager.default.createDirectory(atPath: "\(home)/.config", withIntermediateDirectories: true)
        try FileManager.default.createSymbolicLink(atPath: folders.profile.old, withDestinationPath: "\(home)/disk")
        #expect(read("\(settle().profile)/Chromium/Default/Cookies") == "cookies")
        #expect(try FileManager.default.destinationOfSymbolicLink(atPath: folders.profile.new) == "\(home)/disk" && exists("\(home)/disk/Chromium"))
    }

    @Test func onWindowsTheShellFollowsTheEngine() {
        #expect(Folders.windows(local: "L", exists: { $0 == "L/Cra" }) == "L/Cra")
        #expect(Folders.windows(local: "L", exists: { _ in true }) == "L/Yor" && Folders.windows(local: "L", exists: { _ in false }) == "L/Yor")
    }

    @Test func theDefaultBrowserStaysIt() {
        let list = "[Default Applications]\ntext/html=cra.desktop\nx-scheme-handler/https=cra.desktop;firefox.desktop;\nx-scheme-handler/mailto=mail.desktop\n\n[Added Associations]\nx-scheme-handler/http=yor.desktop;cra.desktop;\n"
        #expect(Folders.associations(list) == "[Default Applications]\ntext/html=yor.desktop\nx-scheme-handler/https=yor.desktop;firefox.desktop;\nx-scheme-handler/mailto=mail.desktop\n\n[Added Associations]\nx-scheme-handler/http=yor.desktop;\n")
        #expect(Folders.associations("[Default Applications]\ntext/html=firefox.desktop\n") == nil && Folders.associations("text/html=not-cra.desktop") == nil)
    }

    @Test func aSitesLauncherStartsYor() {
        let web = "[Desktop Entry]\nName=Chat\nExec=/opt/cra/cra-browser --profile-directory=Default --app-id=abc\nIcon=chrome-abc-Default\n"
        #expect(Folders.launcher(web, program: "/opt/yor/yor-browser", exists: { _ in false }) == web.replacingOccurrences(of: "/opt/cra/cra-browser", with: "/opt/yor/yor-browser"))
        #expect(Folders.launcher("Exec=\"/home/ada/my apps/cra-browser\" --app-id=abc", program: "/home/ada/my apps/yor-browser", exists: { _ in false }) == "Exec=\"/home/ada/my apps/yor-browser\" --app-id=abc")
        #expect(Folders.launcher(web, program: "/opt/yor/yor-browser", exists: { _ in true }) == nil, "the old one is there")
        #expect(Folders.launcher("Exec=/usr/bin/firefox %u", program: "/opt/yor/yor-browser", exists: { _ in false }) == nil)
    }
}
#endif
