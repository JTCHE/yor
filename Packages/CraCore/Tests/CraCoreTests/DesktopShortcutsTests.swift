@testable import CraCore
import Foundation
import Testing

@Suite struct DesktopShortcutsTests {
    private static let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    @Test func theWordsAreTheMacs() throws {
        let mac = try String(contentsOf: Self.root.appending(path: "Sources/Cra/UI/Settings/ShortcutsPane.swift"), encoding: .utf8)
        let rows = mac.matches(of: #/\n {8}"(\w+)": L10n\.key\("([^"]+)"\),/#)
        #expect(rows.count > 80)
        for row in rows where row.1 != "rebuildArcProfiles" && !DesktopShortcuts.own.contains(String(row.1)) {
            #expect(DesktopShortcuts.table[String(row.1)] == String(row.2), "\(row.1)")
        }
        #expect(!DesktopShortcuts.table.values.contains { $0.contains("⌘") || $0.contains("Mac") || $0.contains("Dock") })
    }

    @Test func eachCommandIsDescribed() {
        #expect(DesktopShortcuts.description(of: "newTab", name: "New Tab…") == "Create a new tab.")
        #expect(DesktopShortcuts.description(of: "space3", name: "Space 3") == "Switch to the 3. space.")
        #expect(DesktopShortcuts.description(of: "moveTabToSpace2", name: "") == "Move the current tab, or a Little Window's page, to the 2. space and switch to it.")
        #expect(DesktopShortcuts.description(of: "exportDiagnostics", name: "Export Diagnostics") == "Export Diagnostics.")
    }
}
