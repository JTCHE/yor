import Foundation
import Testing
@testable import CraCore

@Suite struct DesktopExtensionIconTests {
    private typealias Icon = DesktopExtensionIcon

    /// ExtensionsMenu.iconMenu.
    @Test func theRowsAreTheMacs() throws {
        #expect(Icon().menu.map { $0.map(\.title) } == [["Original Icon", "Monochrome"], ["Symbol", "Choose Image…"]])
        func on(_ icon: Icon) -> [String] { icon.menu.flatMap { $0 }.filter { $0.on == true }.map(\.title) }
        #expect(on(Icon()) == ["Original Icon"] && on(Icon(monochrome: true)) == ["Monochrome"] && on(Icon(symbol: "key")) == ["Symbol"] && on(Icon(monochrome: true, imageFile: "a.png")) == ["Monochrome", "Choose Image…"])
        #expect(Icon(symbol: "key").menu[1][0].under?[0].filter { $0.on == true }.map(\.title) == ["key"])
        let root = URL(fileURLWithPath: #filePath).pathComponents.dropLast(5).joined(separator: "/")
        let mac = try String(contentsOfFile: root + "/Sources/Cra/Services/ExtensionStore.swift", encoding: .utf8)
        let list = try #require(mac.components(separatedBy: "static let iconSymbols = [").last?.components(separatedBy: "]").first)
        #expect(list.matches(of: #/"([^"]+)"/#).map { String($0.1) } == Icon.symbols)
    }

    @Test func aClickChangesWhatTheMacsDoes() {
        #expect(Icon(symbol: "key").after("icon:monochrome") == Icon(monochrome: true) && Icon(monochrome: true).after("icon:monochrome") == Icon())
        #expect(Icon(imageFile: "a.png").after("icon:monochrome") == Icon(monochrome: true, imageFile: "a.png"))
        #expect(Icon(monochrome: true, imageFile: "a.png").after("icon:symbol:star") == Icon(monochrome: true, symbol: "star"))
        #expect(Icon(symbol: "key").after("icon:original") == Icon())
        #expect(Icon().after("icon:symbol:trash") == nil && Icon().after("icon:choose") == nil)
    }

    @Test func theMacsFileIsRead() throws {
        let kept = try JSONDecoder().decode([String: Icon].self, from: Data(#"{"abc":{"monochrome":true},"def":{"monochrome":false,"symbol":"key"}}"#.utf8))
        #expect(kept == ["abc": Icon(monochrome: true), "def": Icon(symbol: "key")])
    }
}
