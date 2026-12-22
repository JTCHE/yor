import CraCore
import Foundation
import Testing

@Suite struct DesktopFoldersTests {
    let french = """
    # This file is written by xdg-user-dirs-update
    XDG_DESKTOP_DIR="$HOME/Bureau"
    XDG_DOWNLOAD_DIR="$HOME/Téléchargements/"
    XDG_DOCUMENTS_DIR="/data/My \\"papers\\""
    #XDG_PICTURES_DIR="$HOME/Old"
    XDG_PICTURES_DIR="$HOME/Images"
    """

    @Test func aFolderHasItsNameInTheSystemsLanguage() {
        let path = { DesktopFolders.path($0, file: french, home: "/home/me") }
        #expect(path(.desktop) == "/home/me/Bureau")
        #expect(path(.downloads) == "/home/me/Téléchargements")
        #expect(path(.documents) == "/data/My \"papers\"")
        #expect(path(.pictures) == "/home/me/Images")
    }

    @Test func withoutTheFileOrTurnedOffItsPlainName() {
        #expect(DesktopFolders.Folder.allCases.map { DesktopFolders.path($0, file: nil, home: "/home/me/") }
            == ["/home/me/Documents", "/home/me/Desktop", "/home/me/Downloads", "/home/me/Pictures"])
        for off in ["\"$HOME/\"", "\"$HOME\"", "\"/home/me\"", "$HOME/Images", "\"Images\"", "\"$HOMEs/a\"", "\"/open"] {
            #expect(DesktopFolders.path(.pictures, file: "XDG_PICTURES_DIR=\(off)", home: "/home/me") == "/home/me/Pictures", "\(off)")
        }
    }

    #if os(Linux)
    @Test func thisProcesssAreInItsHomeAndConfiguration() throws {
        let home = FileManager.default.temporaryDirectory.appendingPathComponent("folders-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: home) }
        try FileManager.default.createDirectory(at: home.appendingPathComponent(".config"), withIntermediateDirectories: true)
        #expect(DesktopFolders.url(.pictures, environment: ["HOME": home.path]).path == home.path + "/Pictures")
        try french.write(to: home.appendingPathComponent(".config/user-dirs.dirs"), atomically: true, encoding: .utf8)
        #expect(DesktopFolders.url(.pictures, environment: ["HOME": home.path]).path == home.path + "/Images")
        #expect(DesktopFolders.url(.downloads, environment: ["HOME": "/home/me", "XDG_CONFIG_HOME": home.path + "/.config"]).path == "/home/me/Téléchargements")
    }
    #endif
}
