import CraCore
import Foundation
import Testing

@Suite struct DesktopSiteIconsTests {
    private let tab = UUID(), other = UUID()

    @Test func anIconThatComesTurnsItsTabAndItsHostAlone() {
        var icons = DesktopIconTurns()
        #expect(icons.turns.isEmpty)
        icons.shows(tab, url: "https://Chat.example/c/1", print: "a", incognito: false)
        #expect(Set(icons.turns.keys) == [tab.uuidString, "chat.example"])
    }

    @Test func aBadgeTurnsBothAgainAndASecondTabOfTheSiteOnlyItself() {
        var icons = DesktopIconTurns()
        icons.shows(tab, url: "https://chat.example/", print: "a", incognito: false)
        let first = icons.turns
        icons.shows(other, url: "https://chat.example/2", print: "a", incognito: false)
        #expect(icons.turns["chat.example"] == first["chat.example"])
        #expect(icons.turns[tab.uuidString] == first[tab.uuidString])
        #expect(icons.turns[other.uuidString] != nil)
        icons.shows(tab, url: "https://chat.example/", print: "badge", incognito: false)
        #expect(icons.turns["chat.example"] != first["chat.example"])
        #expect(icons.turns[tab.uuidString] != first[tab.uuidString])
    }

    @Test func anIncognitoPageTellsItsTabAlone() {
        var icons = DesktopIconTurns()
        icons.shows(tab, url: "https://secret.example/", print: "a", incognito: true)
        #expect(Array(icons.turns.keys) == [tab.uuidString])
        icons.gone(tab)
        #expect(icons.turns.isEmpty)
    }

    /// The number of a page that comes back isn't one its picture had before.
    @Test func noTurnComesTwice() {
        var icons = DesktopIconTurns()
        icons.shows(tab, url: "https://a.example/", print: "a", incognito: false)
        let before = icons.turns[tab.uuidString]
        icons.gone(tab)
        icons.shows(tab, url: "https://a.example/", print: "a", incognito: false)
        #expect(icons.turns[tab.uuidString] != before)
    }

    @Test func takenIconsTurnTheirHostsAndAProfileOnce() {
        var icons = DesktopIconTurns()
        icons.taken(["https://a.example/1", "https://a.example/2", "http://b.example:81/", "nothing"])
        #expect(Set(icons.turns.keys) == ["a.example", "b.example"])
        icons.loaded(profile: "Profile 1")
        let once = icons.turns
        icons.loaded(profile: "Profile 1")
        #expect(icons.turns == once && once["Profile 1"] != nil)
    }

    @Test func theFormatsIconsAreKeptIn() {
        func type(_ bytes: [UInt8]) -> String? { SiteIcon.mediaType(of: Data(bytes)) }
        #expect(type([0x89, 0x50, 0x4E, 0x47, 0x0D]) == "image/png")
        #expect(type([0xFF, 0xD8, 0xFF, 0xE0]) == "image/jpeg")
        #expect(type(Array("GIF89a".utf8)) == "image/gif")
        #expect(type(Array("RIFF1234WEBPVP8 ".utf8)) == "image/webp")
        #expect(type([0, 0, 1, 0, 1, 0]) == "image/x-icon")
        #expect(type(Array("BM123".utf8)) == "image/bmp")
        #expect(type(Array("<svg xmlns='http://www.w3.org/2000/svg'/>".utf8)) == "image/svg+xml")
        #expect(type(Array("<html><svg></svg></html>".utf8)) == nil)
        #expect(type(Array("%PDF-1.7".utf8)) == nil)
        #expect(type(Array("RIFF1234WAVE".utf8)) == nil)
        #expect(type([]) == nil)
    }
}
