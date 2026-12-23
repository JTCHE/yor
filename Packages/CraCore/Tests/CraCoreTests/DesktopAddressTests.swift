import CraCore
import Foundation
import Testing

struct DesktopAddressTests {
    private func outside(_ link: String, fromPage: Bool = false) -> DesktopAddress? { DesktopAddress.outside(link, fromPage: fromPage) }

    @Test func aPageOpensFromAnywhere() {
        for fromPage in [false, true] {
            for (link, page) in [("yor://settings", "chrome://settings"), ("yor:history", "chrome://history"), ("YOR://Downloads/", "chrome://downloads/"),
                                 ("yor://settings/content/camera", "chrome://settings/content/camera"), ("yor://extensions?id=abc#x", "chrome://extensions"),
                                 ("yor://about", "chrome://version"), ("yor://help", "chrome://settings/help")] {
                #expect(outside(link, fromPage: fromPage) == .page(page), "\(link)")
            }
        }
    }

    /// What does something as it opens is only typed.
    @Test func nothingElseOfTheEngineDoes() {
        for link in ["yor://restart", "yor://quit", "yor://crash", "yor://kill", "yor://inducebrowsercrashforrealz", "yor://settings@evil.example", "yor://settings/%2e%2e/restart", "yor://", "yor:", "yor://net-export",
                     "chrome://settings", "cra://settings", "yor-settings", "javascript:yor://settings", "yor://yor/index.html"] {
            #expect(outside(link) == nil, "\(link)")
        }
    }

    @Test func otherProgramsHaveWhatTheMacsHave() {
        #expect(outside("yor://commandbar") == .commandBar(query: nil, editing: false))
        #expect(outside("yor://commandbar?query=a%20b&mode=edit") == .commandBar(query: "a b", editing: true))
        #expect(outside("yor://dismiss") == .dismiss)
        #expect(outside("yor://archive") == .place("showArchive") && outside("yor://preferences/") == .place("settings"))
        let space = UUID()
        #expect(outside("yor://open?url=https%3A%2F%2Fa.example%2Fb%3Fc%3Dd%26e&space=\(space)&background=1") == .open("https://a.example/b?c=d&e", space: space, background: true, little: false))
        #expect(outside("yor://open?url=http://a.example&little=1&space=none") == .open("http://a.example", space: nil, background: false, little: true))
        for url in ["file:///etc/passwd", "javascript:alert(1)", "chrome://restart", "yor://quit", "https://", ""] { #expect(outside("yor://open?url=" + url) == nil, "\(url)") }
    }

    /// A click in a page opens a page: it gives no order to the app.
    @Test func aWebPageOnlyOpensPages() {
        for link in ["yor://commandbar?query=x", "yor://dismiss", "yor://archive", "yor://preferences", "yor://open?url=https://a.example"] { #expect(outside(link, fromPage: true) == nil, "\(link)") }
    }

    @Test func typedPlacesAreTheApps() {
        #expect(DesktopAddress.place(typed: "yor://archive") == "showArchive" && DesktopAddress.place(typed: "chrome://easels/") == "viewEasels")
        #expect(DesktopAddress.place(typed: "yor://settings") == nil && DesktopAddress.place(typed: "https://archive") == nil && DesktopAddress.place(typed: "archive") == nil)
        for id in ["openLibrary", "showArchive", "viewMedia", "viewBoosts", "viewEasels", "manageSpaces", "settings", "essentialShortcuts"] {
            #expect(DesktopAddress.placeCommands.contains(id), "\(id)")
        }
    }

    @Test func noLinkOfItsOwnIsTheMacs() {
        for link in DesktopLinks.help.compactMap(\.url) + [DesktopLinks.share, DesktopLinks.releases, DesktopLinks.privacy] {
            #expect(link.hasPrefix("https://yorbrowser.com/") || link.hasPrefix("https://github.com/yorbrowser/yor") || link == "https://discord.gg/dT5fgt6yVk", "\(link)")
        }
    }

    @Test func aGiftGoesToWhoeverMakesYor() {
        #expect(DesktopLinks.help.last?.url == "https://yorbrowser.com/support")
        #expect([DesktopLinks.sponsors, DesktopLinks.kofi] == ["https://github.com/sponsors/dodolereporter", "https://ko-fi.com/dodolereporter"])
    }
}
