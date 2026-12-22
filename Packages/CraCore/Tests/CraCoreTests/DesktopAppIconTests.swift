@testable import CraCore
import Foundation
import Testing

@Suite struct DesktopAppIconTests {
    private static func png(_ w: Int, _ h: Int) -> Data {
        let number = { (n: Int) in [UInt8(n >> 24 & 255), UInt8(n >> 16 & 255), UInt8(n >> 8 & 255), UInt8(n & 255)] }
        return Data([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A] + number(13) + Array("IHDR".utf8) + number(w) + number(h) + [8, 6, 0, 0, 0])
    }

    /// The names and order are the Mac's (AppIconManager.readyMade), and each has its picture.
    @Test func itOffersTheMacsPicturesAndTheOneWithoutAGround() throws {
        let root = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let mac = try String(contentsOf: root.appending(path: "Sources/Cra/Services/AppIconManager.swift"), encoding: .utf8)
        var last = mac.startIndex
        for choice in DesktopAppIcon.readyMade {
            let at = try #require(mac.range(of: #"Option(id: "\#(choice.id)", name: "\#(choice.name)")"#), "\(choice.id)")
            #expect(at.lowerBound > last)
            last = at.lowerBound
        }
        for choice in DesktopAppIcon.marks.dropFirst() + DesktopAppIcon.readyMade {
            #expect(FileManager.default.fileExists(atPath: root.appending(path: "resources/app-icons/\(choice.id).png").path), "\(choice.id)")
        }
        #expect(DesktopAppIcon.marks.map(\.name) == ["No Background", "Original", "Segments", "Midnight", "Mono", "Violet"])
    }

    @Test func aPickThatIsNotThereIsCrasOwn() {
        #expect(DesktopAppIcon.current(nil, hasOwn: true) == "plain" && DesktopAppIcon.current("neon", hasOwn: false) == "neon")
        #expect(DesktopAppIcon.current("custom", hasOwn: false) == "plain" && DesktopAppIcon.current("custom", hasOwn: true) == "custom" && DesktopAppIcon.current("segments-on-moon", hasOwn: false) == "plain")
    }

    @Test func onlySquarePicturesOfTheirSizeAreTaken() throws {
        let all = DesktopAppIcon.sizes.map { Self.png($0, $0).base64EncodedString() }
        #expect(DesktopAppIcon.pictures(all)?.map(\.size) == DesktopAppIcon.sizes)
        #expect(DesktopAppIcon.pictures(Array(all.dropLast())) == nil && DesktopAppIcon.pictures(all.reversed()) == nil)
        #expect(DesktopAppIcon.pictures([Self.png(16, 24).base64EncodedString()] + all.dropFirst()) == nil && DesktopAppIcon.pictures(["not a picture"] + all.dropFirst()) == nil)
    }

    @Test func windowsGetsOneFile() {
        let ico = [UInt8](DesktopAppIcon.ico([(16, Data([1, 2, 3])), (256, Data([4, 5]))]))
        #expect(ico == [0, 0, 1, 0, 2, 0] + [16, 16, 0, 0, 1, 0, 32, 0, 3, 0, 0, 0, 38, 0, 0, 0] + [0, 0, 0, 0, 1, 0, 32, 0, 2, 0, 0, 0, 41, 0, 0, 0] + [1, 2, 3, 4, 5])
        #expect(DesktopAppIcon.launcherFile(48, data: "/home/me/.local/share") == "/home/me/.local/share/icons/hicolor/48x48/apps/cra.png")
    }
}
