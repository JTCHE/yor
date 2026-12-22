import Foundation
import Testing
@testable import CraCore

@Suite("The player with artwork on Windows and Linux")
struct DesktopIslandTests {
    let song = UUID()
    func playing() -> DesktopPlayer {
        var player = DesktopPlayer()
        _ = player.session(song, .active, controllable: true)
        return player
    }
    func answer(_ position: Double, title: String = "Aria", duration: Double = 200, paused: Bool = false) -> String {
        #"{"title":"\#(title)","artist":"Someone","album":"","artwork":[{"src":"https://a.test/64.png","sizes":"64x64"},{"src":"https://a.test/256.png","sizes":"256x256"}],"position":\#(position),"duration":\#(duration),"rate":1,"paused":\#(paused)}"#
    }

    @Test("Reads what plays, and time going by is no news")
    func reads() throws {
        var player = playing()
        let artwork = player.reads(song, answer(10), now: 100)
        #expect(artwork == "https://a.test/256.png")
        let card = DesktopIsland.Card(try #require(player.entry(song)), tabTitle: "▶ Tab", artwork: "data:x")
        #expect(card.name == "Aria" && card.artist == "Someone" && card.artwork == "data:x")
        #expect(card.clock == .init(position: 10, duration: 200, rate: 1, playing: true, at: 100))
        #expect(card.leading.action == "skipBack" && card.trailing.symbol == "goforward.15" && card.trailing.help == "Ahead 15 Seconds")
        let before = player
        _ = player.reads(song, answer(12.1), now: 102)
        #expect(player == before)
        _ = player.reads(song, answer(80), now: 104)
        #expect(player.entry(song)?.clock?.position == 80)
        _ = player.reads(song, answer(80, paused: true), now: 104)
        #expect(player.entry(song)?.clock?.playing != true)
        _ = player.reads(song, "", now: 106)
        #expect(player.entry(song)?.media == nil && player.entry(song)?.clock == nil)
        let nobody = player.reads(UUID(), answer(1), now: 1)
        #expect(nobody == nil)
    }

    @Test("A page's own tracks, a live stream, and one that plays elsewhere")
    func sides() throws {
        var player = playing()
        player.controls(song, actions: ["nexttrack"], microphone: nil, camera: nil)
        _ = player.reads(song, answer(3, duration: -1), now: 1)
        var card = DesktopIsland.Card(try #require(player.entry(song)), tabTitle: "", artwork: nil)
        #expect(card.leading == .init(action: "previoustrack", symbol: "backward.end.fill", help: nil) && card.trailing.help == "Next Track")
        #expect(card.clock != nil && card.clock?.duration == nil)
        // #1188: an element paused while the card plays isn't the track.
        _ = player.reads(song, answer(4, paused: true), now: 2)
        card = DesktopIsland.Card(try #require(player.entry(song)), tabTitle: "", artwork: nil)
        #expect(card.clock == nil && card.name == "Aria")
    }

    @Test("Seeks in the element it reads")
    func seeks() {
        #expect(DesktopIsland.seek(by: -15, to: nil)?.hasSuffix(")(-15.0, null)") == true)
        #expect(DesktopIsland.seek(by: 0, to: 42)?.hasSuffix(")(0.0, 42.0)") == true)
        #expect(DesktopIsland.seek(by: 0, to: .infinity) == nil)
    }

    @Test("Keeps the last pictures, and asks once")
    func artworks() {
        var all = DesktopArtworks()
        let wanted = ["https://a.test/0", "https://a.test/0", "file:///etc/passwd", "chrome://settings"].map { all.wants($0) }
        #expect(wanted == [true, false, false, false])
        all.loaded("https://a.test/0", "")
        let again = all.wants("https://a.test/0")
        #expect(all["https://a.test/0"] == nil && !again)
        for i in 1...25 {
            let new = all.wants("https://a.test/\(i)")
            #expect(new)
            all.loaded("https://a.test/\(i)", "data:\(i)")
        }
        let forgotten = all.wants("https://a.test/1")
        #expect(all["https://a.test/1"] == nil && all["https://a.test/25"] == "data:25" && all[nil] == nil && forgotten)
    }

    @Test func theInterfaceLaysItOutAsCraCoreDoes() throws {
        let root = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let file = root.appending(path: "desktop/ui/test/island-samples.json")
        if ProcessInfo.processInfo.environment["CRA_UPDATE_LOOK"] != nil { try DesktopIsland.samples.write(to: file, atomically: true, encoding: .utf8) }
        #expect(try String(contentsOf: file, encoding: .utf8) == DesktopIsland.samples)
    }
}
