import CraCore
import Foundation
import Testing

@Suite struct StoreExtensionsTests {
    private let on = String(repeating: "a", count: 32), named = String(repeating: "b", count: 32)
    private func id(_ letter: String) -> String { String(repeating: letter, count: 32) }

    private func read(_ settings: [String: Any], _ files: [String: Any]) throws -> [StoreExtension] {
        let data = try JSONSerialization.data(withJSONObject: ["extensions": ["settings": settings]])
        return StoreExtensions.installed(preferences: [data]) { path in files[path].flatMap { try? JSONSerialization.data(withJSONObject: $0) } }
    }

    private let google = "https://clients2.google.com/service/update2/crx"

    @Test func thoseOfTheStoreThatAreOn() throws {
        let found = try read([
            on: ["location": 1, "path": "\(on)/1.0_0", "state": 1],
            // Windows' own separators, and a name in the extension's words.
            named: ["location": 1, "path": "\(named)\\2.0_0", "disable_reasons": [Int]()],
            id("c"): ["location": 1, "path": "c/1", "state": 0],
            id("d"): ["location": 1, "path": "d/1", "disable_reasons": [1]],
            id("e"): ["location": 4, "path": "/home/ada/unpacked"],
            id("f"): ["location": 1, "path": "f/1", "was_installed_by_default": true],
            id("g"): ["location": 1, "path": "g/1"],
            id("h"): ["location": 1, "path": "h/1"],
            id("i"): ["location": 1, "path": "../../i/1"],
            id("j"): ["location": 1, "path": "j/1"],
            "short": ["location": 1, "path": "a/1"],
        ], [
            "\(on)/1.0_0/manifest.json": ["name": "Zebra", "update_url": google],
            "\(named)/2.0_0/manifest.json": ["name": "__MSG_appName__", "default_locale": "fr", "update_url": google],
            "\(named)/2.0_0/_locales/fr/messages.json": ["appname": ["message": "Abeille"]],
            "c/1/manifest.json": ["name": "Off", "update_url": google], "d/1/manifest.json": ["name": "Off too", "update_url": google],
            "f/1/manifest.json": ["name": "Came with Chrome", "update_url": google],
            "g/1/manifest.json": ["name": "Edge's", "update_url": "https://edge.microsoft.com/extensionwebstorebase/v1/crx"],
            "h/1/manifest.json": ["name": "A theme", "theme": [String: Any](), "update_url": google],
            "../../i/1/manifest.json": ["name": "Elsewhere", "update_url": google],
            "j/1/manifest.json": ["name": "Dropped in by hand"],
            "a/1/manifest.json": ["name": "Not an id", "update_url": google],
        ])
        #expect(found == [StoreExtension(id: named, name: "Abeille"), StoreExtension(id: on, name: "Zebra")])
        #expect(found.last?.page == "https://chromewebstore.google.com/detail/\(on)")
    }

    @Test func withoutAnUpdateAddressTheBrowserSays() throws {
        let files = ["a/1/manifest.json": ["name": "One"]]
        #expect(try read([on: ["location": 1, "path": "a/1", "from_webstore": true]], files).map(\.name) == ["One"])
        #expect(try read([on: ["location": 1, "path": "a/1", "from_webstore": false]], files).isEmpty)
    }

    /// The import window lists each with its picture and version, as the Mac's does.
    @Test func eachHasItsPictureAndVersion() throws {
        func one(_ manifest: [String: Any]) throws -> StoreExtension? {
            let data = try JSONSerialization.data(withJSONObject: ["extensions": ["settings": [on: ["location": 1, "path": "a/1", "from_webstore": true]]]])
            return try StoreExtensions.installed(preferences: [data]) { path in
                path == "a/1/manifest.json" ? try? JSONSerialization.data(withJSONObject: manifest) : Data(path.utf8)
            }.first
        }
        let sizes = ["16": "i/16.png", "48": "/i/48.png", "128": "i/128.png"]
        let all = try #require(try one(["name": "One", "version": "1.2", "icons": sizes]))
        #expect(all.version == "1.2" && all.icon == Data("a/1/i/48.png".utf8))
        #expect(try one(["name": "One", "version": "1.2", "version_name": "1.2 beta", "icons": ["16": "i/16.png", "32": "i/32.png"]]).map { [$0.version, String(decoding: $0.icon ?? Data(), as: UTF8.self)] } == ["1.2 beta", "a/1/i/32.png"])
        #expect(try one(["name": "One", "icons": ["48": "../../secret.png"]])?.icon == nil)
        #expect(try one(["name": "One"])?.icon == nil)
    }

    @Test func securePreferencesWin() throws {
        func prefs(_ state: Int) throws -> Data {
            try JSONSerialization.data(withJSONObject: ["extensions": ["settings": [on: ["location": 1, "path": "a/1", "state": state, "from_webstore": true]]]])
        }
        let manifest = try JSONSerialization.data(withJSONObject: ["name": "One"])
        #expect(StoreExtensions.installed(preferences: [try prefs(1), try prefs(0)]) { _ in manifest }.isEmpty)
        #expect(StoreExtensions.installed(preferences: [Data("damaged".utf8), try prefs(1)]) { _ in manifest }.count == 1)
    }
}
