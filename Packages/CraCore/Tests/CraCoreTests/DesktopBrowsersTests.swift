import Testing
@testable import CraCore

struct DesktopBrowsersTests {
    private let linux = DesktopBrowsers.all(.linux, .init(home: "/home/a", config: "/home/a/.config"))
    private let windows = DesktopBrowsers.all(.windows, .init(home: "C:/Users/a", config: "C:/Users/a/AppData/Roaming", local: "C:/Users/a/AppData/Local"))

    @Test func theFirstFolderThatIsThereIsRead() throws {
        let chrome = try #require(linux.first { $0.id == "chrome" })
        let own = "/home/a/.config/google-chrome", flatpak = "/home/a/.var/app/com.google.Chrome/config/google-chrome"
        #expect(chrome.folder { _ in true } == own)
        #expect(chrome.folder { $0 == flatpak } == flatpak)
        #expect(chrome.folder { _ in false } == own)
        let firefox = try #require(linux.first { $0.id == "firefox" })
        #expect(firefox.folder { $0 == "/home/a/.config/mozilla/firefox" } == "/home/a/.config/mozilla/firefox")
        #expect(firefox.folder { _ in true } == "/home/a/.mozilla/firefox")
    }

    /// The browsers without a name of their own in the keyring use the one they are built from.
    @Test func keyringNames() {
        #expect(Dictionary(uniqueKeysWithValues: linux.compactMap { b in b.keyring.map { (b.id, $0) } })
                == ["chrome": "Chrome", "brave": "Brave", "edge": "Chromium", "opera": "Chromium", "vivaldi": "Chrome", "chromium": "Chromium", "helium": "Chromium"])
    }

    /// The import list knows them all, and names each once.
    @Test func everyBrowserIsOneTheListOrders() {
        for browsers in [linux, windows] {
            #expect(Set(browsers.map(\.id)).isSubset(of: ImportSourceList.order))
            #expect(Set(browsers.map(\.id)).count == browsers.count)
            #expect(browsers.allSatisfy { !$0.folders.isEmpty })
        }
        #expect(windows.contains { $0.id == "arc" } && !linux.contains { $0.id == "arc" })
        #expect(windows.first { $0.id == "edge" }?.folders == ["C:/Users/a/AppData/Local/Microsoft/Edge/User Data"])
    }

    @Test func words() {
        #expect(DesktopWords.onThisComputer("Arc data was not found on this Mac.") == "Arc data was not found on this computer.")
        #expect(DesktopWords.onThisComputer("macOS did not unlock Chrome's data.") == "Your keyring did not unlock Chrome's data.")
    }
}
