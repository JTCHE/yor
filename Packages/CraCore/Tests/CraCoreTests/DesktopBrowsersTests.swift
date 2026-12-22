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

    /// A Store package's folder ends in a hash of its publisher.
    @Test func aPackageIsFoundByItsName() throws {
        let local = "C:/Users/a/AppData/Local", packages = "\(local)/Packages"
        let names = ["Mozilla.Firefox_n80bbvh6b1yt2", "TheBrowserCompany.ArcOther_x", "TheBrowserCompany.Arc_ttt1ap7aakyb4", "TheBrowserCompany.Dia_ttt1ap7aakyb4"]
        func folder(_ id: String, without gone: String? = nil) throws -> String {
            try #require(windows.first { $0.id == id }).folder(exists: { !$0.contains("*") && $0 != gone }, list: { $0 == packages ? names : [] })
        }
        #expect(try folder("arc") == "\(packages)/TheBrowserCompany.Arc_ttt1ap7aakyb4/LocalCache/Local/Arc")
        let dia = "\(packages)/TheBrowserCompany.Dia_ttt1ap7aakyb4/LocalCache/Local/Dia/User Data"
        #expect(try folder("dia") == dia)
        #expect(try folder("dia", without: dia) == "\(local)/Dia/User Data")
        #expect(try folder("firefox") == "C:/Users/a/AppData/Roaming/Mozilla/Firefox")
        #expect(try folder("firefox", without: "C:/Users/a/AppData/Roaming/Mozilla/Firefox") == "\(packages)/Mozilla.Firefox_n80bbvh6b1yt2/LocalCache/Roaming/Mozilla/Firefox")
        #expect(try folder("zen") == "C:/Users/a/AppData/Roaming/zen")
        // Not there, and none like it.
        let arc = try #require(windows.first { $0.id == "arc" })
        #expect(arc.folder(exists: { _ in false }, list: { _ in names }) == arc.folders[0])
    }

    @Test func words() {
        #expect(DesktopWords.onThisComputer("Arc data was not found on this Mac.") == "Arc data was not found on this computer.")
        #expect(DesktopWords.onThisComputer("macOS did not unlock Chrome's data.") == "Your keyring did not unlock Chrome's data.")
    }
}
