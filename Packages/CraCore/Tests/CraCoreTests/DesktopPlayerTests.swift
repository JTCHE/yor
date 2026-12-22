import Foundation
import Testing
@testable import CraCore

@Suite("The sidebar's player on Windows and Linux")
struct DesktopPlayerTests {
    let song = UUID(), film = UUID(), call = UUID()
    func shown(_ player: DesktopPlayer, on: Bool = true) -> [UUID] { player.shown(playerOn: on).map(\.id) }

    @Test("A tab left while it plays has a card until it is shown again; one left paused has none")
    func leaving() {
        var player = DesktopPlayer()
        player.shows([song])
        #expect(player.session(song, .active, controllable: true) == .read)
        #expect(shown(player) == [])
        player.shows([film])
        #expect(shown(player) == [song])
        #expect(shown(player, on: false) == [])
        #expect(player.session(song, .suspended, controllable: true) == .nothing)
        #expect(shown(player) == [song])
        #expect(player.entry(song)?.playing == false)
        player.shows([song])
        player.shows([film])
        #expect(shown(player) == [])
    }

    @Test("A ding makes none, and an ended track goes after a moment unless the next one starts")
    func endings() {
        var player = DesktopPlayer()
        #expect(player.session(film, .active, controllable: false) == .nothing)
        #expect(player.entries.isEmpty)
        _ = player.session(song, .active, controllable: true)
        #expect(player.session(song, .inactive, controllable: false) == .endsLater(1))
        #expect(player.session(song, .inactive, controllable: false) == .nothing)
        _ = player.session(song, .active, controllable: true)
        player.ended(song, 1)
        #expect(shown(player) == [song])
        #expect(player.session(song, .inactive, controllable: true) == .endsLater(2))
        player.ended(song, 2)
        #expect(player.entries.isEmpty)
    }

    @Test("A call has a card of its own, with its microphone and camera, for as long as it lasts")
    func calls() {
        var player = DesktopPlayer()
        #expect(player.captures(call, true) == .read)
        player.controls(call, actions: ["togglemicrophone"], microphone: "off", camera: nil)
        let state = player.entry(call)?.call
        #expect(state?.symbol(.microphone) == "mic.slash")
        #expect(state?.symbol(.camera) == "video.fill")
        #expect(state?.enabled(.microphone) == true)
        #expect(state?.enabled(.camera) == false)
        #expect(player.captures(call, false) == .nothing)
        #expect(player.entries.isEmpty)
        // Music that played before the call keeps its card after.
        _ = player.session(song, .active, controllable: true)
        _ = player.captures(song, true)
        #expect(player.captures(song, false) == .nothing)
        #expect(player.entry(song)?.call == nil)
        #expect(player.entries.count == 1)
        // Music that ended during it goes with it.
        _ = player.captures(song, true)
        #expect(player.session(song, .inactive, controllable: false) == .nothing)
        _ = player.captures(song, false)
        #expect(player.entries.isEmpty)
    }

    @Test("Oldest first, and none while its video is out or may still go")
    func pictures() {
        var player = DesktopPlayer()
        for id in [song, film] { _ = player.session(id, .active, controllable: true) }
        #expect(shown(player) == [song, film])
        player.awaitsPicture(film, true)
        #expect(shown(player) == [song])
        player.pictureInPicture(film, true)
        #expect(shown(player) == [song])
        player.pictureInPicture(film, false)
        #expect(shown(player) == [song, film])
        // Minimize, on a video with no sound (#434).
        player.pictureInPicture(call, true)
        player.pictureInPicture(call, false)
        player.minimized(call, playing: false)
        #expect(shown(player) == [song, film, call])
        #expect(player.entry(call)?.hasVideo == true)
    }

    @Test("What the page's handlers take, and what takes a card away")
    func controls() {
        var player = DesktopPlayer()
        _ = player.session(song, .active, controllable: true)
        player.controls(song, actions: ["nexttrack", "pause"], microphone: nil, camera: nil)
        #expect(player.entry(song)?.hasNext == true)
        #expect(player.entry(song)?.hasPrevious == false)
        #expect(player.entry(song)?.call == nil)
        player.navigated(song, audible: true)
        #expect(player.entries.count == 1)
        player.navigated(song, audible: false)
        #expect(player.entries.isEmpty)
        _ = player.session(song, .active, controllable: true)
        player.gone(song)
        #expect(player == DesktopPlayer())
    }

    @Test("Its colours are the Mac's")
    func colours() {
        var theme = SpaceTheme.presets[0]
        for theme in SpaceTheme.presets {
            let look = DesktopPlayerLook(theme: theme, systemDark: false)
            #expect(look.ink == (look.dark ? "rgb(255 255 255 / 0.66)" : "rgb(0 0 0 / 0.5)"))
            #expect(DesktopPlayerLook(theme: theme, systemDark: false, tint: .theme).fill != look.fill)
        }
        theme.colors = ["#808080"]
        theme.extendedColors = nil
        theme.accent = nil
        #expect(DesktopPlayerLook(theme: theme, systemDark: false, forcedDark: false).fill == (theme.resolved(systemDark: false).isDark
            ? DesktopPalette.css(RGB.black.mixed(with: SpaceTheme.shadedDark("#808080"), 0.15)) : "rgb(254 254 254)"))
    }
}
