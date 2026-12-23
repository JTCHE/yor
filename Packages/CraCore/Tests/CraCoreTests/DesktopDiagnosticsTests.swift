@testable import CraCore
import Foundation
import Testing

@Suite struct DesktopDiagnosticsTests {
    private let cra = DesktopDiagnostics(version: "0.1.0-alpha.4", engine: "159.0.8154.113", system: "Ubuntu 24.04.1 LTS")

    @Test func theVersionIsCopiedAsOnTheMac() {
        #expect(cra.line == "Yor 0.1.0-alpha.4 · Chromium 159.0.8154.113")
        #expect(cra.info == "Yor 0.1.0-alpha.4\nChromium 159.0.8154.113\nUbuntu 24.04.1 LTS")
        #expect(DesktopDiagnostics(version: nil, engine: nil, system: "Windows 11").info == "Yor dev\nWindows 11")
    }

    @Test func aboutHasTheVersionTheEngineAndTheFolder() throws {
        let about = DesktopSettings.sections(.about, AppSettings(), about: .init(cra: cra, folder: "/home/me/.local/share/Cra"))
        let row = try #require(about.first?.rows.first)
        #expect(row.id == "about" && row.title == "Cra 0.1.0-alpha.4" && row.detail == "Chromium 159.0.8154.113" && row.note == "/home/me/.local/share/Cra" && row.button == "Copy the Cra version")
        #expect(!DesktopSettings.sections(.about, AppSettings()).flatMap(\.rows).contains { $0.id == "about" })
    }

    @Test func troubleshootingIsTheMacs() {
        let help = DesktopAppMenu.groups.joined().first { $0.title == "Help" }?.under.joined().first { $0.title == "Troubleshooting" }
        #expect(help?.title == "Troubleshooting" && help?.under.map { $0.map(\.action) } == [["exportDiagnostics"], ["taskManager", "revealData", "copyAppInfo"]])
    }

    /// The zip goes to a public issue.
    @Test func theZipNamesNeitherThePersonNorTheirPages() throws {
        var settings = AppSettings()
        settings.memberName = "Jo Secret"
        settings.keepActiveSites = [.init(host: "private.example")]
        let summary = cra.summary(.init(memory: 16 << 30, cores: 8, program: "/home/jo/Cra", minutes: 3, spaces: 2, profiles: 1, tabs: 40, extensions: ["Blocker 1.2 [abc]"]), settings: settings)
        #expect(summary.contains("16 GB, 8 cores") && summary.contains("  keepActiveSites: 1 of them") && summary.contains("  Blocker 1.2 [abc]"))
        #expect(!summary.contains("Secret") && !summary.contains("private.example"))
        let pages = DesktopDiagnostics.pages([[.init(id: UUID(), host: "a.example", loading: false)], [.init(id: UUID(), host: nil, loading: true)]])
        #expect(pages.contains("Window 2: 1 pages on screen") && pages.contains("(incognito), loading=true"))
        let files = [(name: "summary.txt", text: summary), (name: "cra.log", text: "opened https://a.example/inbox?id=4 C:/Users/jo/x")]
        let zip = String(decoding: DesktopDiagnostics.zip(files, in: "F", home: "/home/jo", hiding: nil), as: UTF8.self)
        #expect(zip.contains("F/summary.txt") && zip.contains("Running from: ~/Cra") && zip.contains("opened https://a.example/…") && !zip.contains("inbox"))
        let hidden = String(decoding: DesktopDiagnostics.zip(files, in: "F", home: #"C:\Users\jo"#, hiding: ["a.example"]), as: UTF8.self)
        #expect(hidden.contains("site-1") && !hidden.contains("a.example") && hidden.contains(" ~/x"))
        #expect(DesktopDiagnostics.folder(Date(timeIntervalSince1970: 0), zone: .gmt) == "Yor Diagnostics 1970-01-01 00.00")
    }

    @Test func aZipIsWhatItsReadersExpect() {
        #expect(ZipFile.crc(Data("123456789".utf8)) == 0xCBF4_3926)
        // Python's zipfile and unzip read these bytes.
        let zip = ZipFile.stored([("a/é.txt", Data("hi".utf8))])
        #expect(zip.base64EncodedString() == "UEsDBBQAAAgAAAAAIQCsKpPYAgAAAAIAAAAIAAAAYS/DqS50eHRoaVBLAQIUABQAAAgAAAAAIQCsKpPYAgAAAAIAAAAIAAAAAAAAAAAAAAAAAAAAAABhL8OpLnR4dFBLBQYAAAAAAQABADYAAAAoAAAAAAA=")
    }
}
