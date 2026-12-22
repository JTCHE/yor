import Foundation
import Testing
@testable import CraCore

/// The icon picker on Windows and Linux (desktop/ui): its list and its search are these, though its interface runs them.
@Suite struct DesktopIconTests {
    private static let ui = URL(filePath: #filePath).deletingLastPathComponent().appending(path: "../../../../desktop/ui").standardizedFileURL

    /// Every icon the Mac's Icon tab offers has a glyph, in the Mac's order.
    @Test func thePickersListIsTheMacs() throws {
        let text = try String(contentsOf: Self.ui.appending(path: "symbols.json"), encoding: .utf8)
        let names = text.matches(of: #/"([^"]+)": "[^"]+"/#).map { String($0.1) }
        #expect(names == SpaceIcon.pickerSymbols)
    }

    /// The interface's folder grid: Arc's 24 by the names the Mac saves, and the three a folder would draw otherwise left out.
    @Test func theFoldersGridIsTheMacs() throws {
        let text = try String(contentsOf: Self.ui.appending(path: "src/symbols.ts"), encoding: .utf8)
        let list = try #require(text.firstMatch(of: #/ion: string\]\[\] = ([\s\S]*?);/#)).1
        #expect(list.matches(of: #/\["(\w+)", t\("\w+"\), "[\w-]+"\]/#).map { String($0.1) } == FolderSymbol.allCases.map(\.rawValue))
        let stands = try #require(text.firstMatch(of: #/stands = new Set\(\[(.*?)\]\)/#)).1.matches(of: #/"([^"]+)"/#).map { String($0.1) }
        #expect(stands == SpaceIcon.pickerSymbols.filter { ArcSpaceIcon.ionicon(forSymbol: $0) != nil })
    }

    @Test func aFoldersTonesAreTheMacs() {
        let light = DesktopPalette(theme: SpaceTheme(colors: ["#A5A7F3"], intensity: 0.5, noise: 0, appearance: "light"), systemDark: false)
        let tones = FolderTones(themeColor: "#A5A7F3", dark: false)
        #expect([light.folderTint, light.folderFill, light.folderBack] == [tones.outline, tones.front, tones.back].map(DesktopPalette.css))
        // Dark: white over the sidebar, front and back alike.
        let dark = DesktopPalette(theme: SpaceTheme(colors: ["#A5A7F3"], intensity: 0.5, noise: 0, appearance: "dark"), systemDark: true)
        #expect(dark.folderFill == dark.folderBack && dark.folderTint != dark.folderFill)
    }

    struct Sample: Codable, Equatable { var query: String; var scope: String; var found: [String] }

    /// The interface's search is checked against this one's results (desktop/ui/test/ui.test.ts), fewer the names it can't draw.
    @Test func theSearchsSamplesAreCurrent() throws {
        let catalog = SFSymbolCatalog(platform: .macOS, version: .init(majorVersion: 14, minorVersion: 0, patchVersion: 0))
        let asked = [("star", "suggested"), ("home", "suggested"), ("cake", "all"), ("cloud rain", "all"), ("mu", "suggested"), ("code", "all"), ("", "nature"), ("ca", "commerce"), ("heart fill", "all"), ("zzz", "all")]
        let samples = asked.map { query, scope in
            Sample(query: query, scope: scope, found: catalog.pickerResults(query: query, scope: scope == "suggested" ? .suggested : scope == "all" ? .all : .category(scope), suggestions: SpaceIcon.pickerSymbols))
        }
        let file = Self.ui.appending(path: "test/symbol-samples.json")
        if ProcessInfo.processInfo.environment["CRA_UPDATE_LOOK"] == "1" {
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.sortedKeys]
            try encoder.encode(samples).write(to: file)
        }
        #expect(try JSONDecoder().decode([Sample].self, from: Data(contentsOf: file)) == samples)
    }

    @Test func onlyASmallPNGIsAPicture() {
        func png(_ w: [UInt8], _ h: [UInt8]) -> Data { Data([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a, 0, 0, 0, 13] + Array("IHDR".utf8) + w + h + [8, 6]) }
        #expect(DesktopIcon.isStoredPicture(png([0, 0, 0, 96], [0, 0, 0, 96])) && DesktopIcon.isStoredPicture(png([0, 0, 1, 128], [0, 0, 0, 1])))
        #expect(!DesktopIcon.isStoredPicture(png([0, 0, 1, 129], [0, 0, 0, 96])) && !DesktopIcon.isStoredPicture(png([0, 0, 0, 0], [0, 0, 0, 96])))
        #expect(!DesktopIcon.isStoredPicture(Data("<svg/>".utf8)) && !DesktopIcon.isStoredPicture(Data()))
    }
}
