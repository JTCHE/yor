import CraCore
import Foundation
import Testing

@Suite struct DesktopLookTests {
    private let root = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    @Test func theInterfaceDrawsWithCraCoresSizes() throws {
        let file = root.appending(path: "desktop/ui/src/look.css")
        if ProcessInfo.processInfo.environment["CRA_UPDATE_LOOK"] != nil {
            try DesktopLook.css.write(to: file, atomically: true, encoding: .utf8)
        }
        #expect(try String(contentsOf: file, encoding: .utf8) == DesktopLook.css)
    }

    /// The interface's grain is ThemeGrain's, as grey PNGs.
    @Test(arguments: ThemeOverlay.allCases) func theInterfaceHasCraCoresGrain(texture: ThemeOverlay) throws {
        let file = root.appending(path: "desktop/ui/public/grain/\(texture.rawValue).png"), png = Self.png(ThemeGrain.tile(texture), side: 192)
        if ProcessInfo.processInfo.environment["CRA_UPDATE_LOOK"] != nil {
            try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
            try png.write(to: file)
        }
        #expect(try Data(contentsOf: file) == png)
    }

    /// An 8-bit grey PNG, its pixels stored as they are.
    private static func png(_ grey: [UInt8], side: Int) -> Data {
        func word(_ n: UInt32) -> [UInt8] { [24, 16, 8, 0].map { UInt8(truncatingIfNeeded: n >> $0) } }
        func chunk(_ name: String, _ body: [UInt8]) -> [UInt8] {
            let named = Array(name.utf8) + body
            var crc: UInt32 = ~0
            for byte in named {
                crc ^= UInt32(byte)
                for _ in 0..<8 { crc = crc & 1 == 1 ? (crc >> 1) ^ 0xEDB8_8320 : crc >> 1 }
            }
            return word(UInt32(body.count)) + named + word(~crc)
        }
        let raw = (0..<side).flatMap { [0] + grey[$0 * side..<($0 + 1) * side] }
        var (a, b): (UInt32, UInt32) = (1, 0)
        for byte in raw { a = (a + UInt32(byte)) % 65521; b = (b + a) % 65521 }
        let n = UInt16(raw.count)
        let stored: [UInt8] = [0x78, 1, 1, UInt8(n & 255), UInt8(n >> 8), UInt8(~n & 255), UInt8(~n >> 8)] + raw + word(b << 16 | a)
        let head = word(UInt32(side)) + word(UInt32(side)) + [8, 0, 0, 0, 0]
        return Data([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A] + chunk("IHDR", head) + chunk("IDAT", stored) + chunk("IEND", []))
    }

    @Test(arguments: DesktopLook.theme.map(\.name)) func theMacAppHasTheSameSize(name: String) throws {
        let theme = try String(contentsOf: root.appending(path: "Sources/Cra/UI/Theme.swift"), encoding: .utf8)
        let value = try #require(DesktopLook.theme.first { $0.name == name }).value
        // The page card's comes from the design tokens.
        let written = name == "contentCornerRadius" && Double(Design.Radius.pageCard) == Double(value) ? "Design.Radius.pageCard" : "\(Int(value))"
        #expect(theme.contains("static let \(name): CGFloat = \(written)\n"))
    }

    @Test(arguments: DesktopLook.measured.map(\.name)) func theMacAppMeasuresTheSame(name: String) throws {
        let size = try #require(DesktopLook.measured.first { $0.name == name })
        #expect(try String(contentsOf: root.appending(path: "Sources/Cra/UI/\(size.file)"), encoding: .utf8).contains(size.line))
        #expect(size.line.hasSuffix(String(Int(size.value))))
    }

    @Test func theEngineLaysOutWithTheMacAppsSizes() throws {
        let layout = try String(contentsOf: root.appending(path: "engine/chromium/cra_desktop/cra_layout.cc"), encoding: .utf8)
        let window = try String(contentsOf: root.appending(path: "Sources/Cra/UI/Windows/MainWindowController.swift"), encoding: .utf8)
        let panes = try String(contentsOf: root.appending(path: "engine/chromium/cra_desktop/panes.cc"), encoding: .utf8)
        let header = try String(contentsOf: root.appending(path: "engine/chromium/cra_desktop/panes.h"), encoding: .utf8)
        #expect(header.contains("kCorner = 6;") && panes.contains("kBar = 32;"))
        #expect(layout.contains("kSidebarWidth = 328;") && layout.contains("kContentInset = 10;"))
        let view = try String(contentsOf: root.appending(path: "engine/chromium/cra_desktop/cra_view.cc"), encoding: .utf8)
        let little = try String(contentsOf: root.appending(path: "Sources/Cra/UI/Windows/LittleWindowController.swift"), encoding: .utf8)
        #expect(view.contains("kMinimum(640, 420);") && window.contains("window.minSize = NSSize(width: 640, height: 420)"))
        #expect(view.contains("kLittleMinimum(480, 360);") && little.contains("static let minSize = NSSize(width: 480, height: 360)"))
    }
}
