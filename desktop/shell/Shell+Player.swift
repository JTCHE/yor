import CraCore
import Foundation

/// The cards at the bottom of the sidebar (DesktopPlayer), oldest first, and their colours.
struct PlayerState: Encodable {
    struct Card: Encodable {
        var id: UUID
        var title: String
        /// Whose icon it shows, as a row has it.
        var url: String?
        var profile: String?
        var icon: String?
        var inked: Bool?
        var playing: Bool
        var previous: Bool
        var next: Bool
        var video: Bool
        var volume: Double
        /// A call has these two in place of all the rest.
        var call: [Call]?
        /// The player with artwork's.
        var island: DesktopIsland.Card?
        /// Its cover, for its colours alone (nowPlayingArtworkGradient).
        var cover: String?
        /// PlayerCall's button: what it runs, its symbol, and its tip when it does something.
        struct Call: Encodable { var action: String; var symbol: String; var help: String? }
    }
    var cards: [Card]
    var island: Bool?
    /// Open, a card takes its cover's colours.
    var gradient: Bool?
    var look: DesktopPlayerLook
}

extension Shell {
    /// This window's: the tabs whose page it has.
    var playerState: PlayerState? {
        let shown = shared.player.shown(playerOn: store.settings.sidebarPlayer).filter { (shared.holders[$0.id] ?? store.lastNormalWindowID) == window && !store.isLocked(item: $0.id) }
        guard !shown.isEmpty else { return nil }
        let island = store.settings.nowPlayingStyle == .island, gradient = store.settings.nowPlayingArtworkGradient
        return .init(cards: shown.compactMap { entry in
            guard let item = store.item(entry.id) else { return nil }
            let key = item.tab?.customIconKey, title = item.pageTitle.isEmpty ? item.displayTitle : item.pageTitle
            return .init(id: entry.id, title: title, url: item.tab?.url, profile: profileFolder(of: entry.id),
                         icon: key.flatMap { Self.picture(TabIcons.picture($0)) }, inked: key.map(TabCustomIcon.followsTheme) == true ? true : nil,
                         playing: entry.playing, previous: entry.hasPrevious, next: entry.hasNext, video: entry.hasVideo, volume: entry.volume,
                         call: entry.call.map { call in PlayerCall.Button.allCases.map { .init(action: $0.rawValue, symbol: call.symbol($0), help: call.enabled($0) ? call.help($0) : nil) } },
                         island: island ? .init(entry, tabTitle: title, artwork: shared.artworks[entry.media?.artworkURL(forPixels: DesktopIsland.pixels)]) : nil,
                         cover: gradient && !island && entry.call == nil ? shared.artworks[hand.covers.urls[entry.id]] : nil)
        }, island: island ? true : nil, gradient: gradient ? true : nil, look: DesktopPlayerLook(theme: store.focusedSpace.theme, systemDark: systemDark, forcedDark: forcedDark, tint: store.settings.nowPlayingTint, translucent: store.settings.translucentSidebar))
    }

    /// `title` pressed on the card of the tab `id`; "volume": `x`. "covers": the cards `ids` are in sight in the open stack.
    func run(player command: ShellCommand) -> Bool {
        if command.title == "covers" {
            readCovers(of: command.ids ?? [])
            return true
        }
        guard let id = command.id, let entry = shared.player.entry(id), let title = command.title else { return false }
        switch title {
        case "toggle": shared.togglePlayback(id, cardPlaying: entry.playing)
        case "previoustrack", "nexttrack": shared.play(id, title)
        case "dismiss":
            shared.player.remove(id)
            shared.play(id, "pause")
        case "pictureInPicture": shared.togglePicture(id)
        case "skipBack": shared.seek(id, by: -NowPlayingIsland.skipSeconds)
        case "skipAhead": shared.seek(id, by: NowPlayingIsland.skipSeconds)
        case "seek":
            guard let x = command.x, x.isFinite, NowPlayingIsland.canSeek(entry.media) else { return false }
            shared.seek(id, to: x)
        case "volume":
            guard let x = command.x else { return false }
            let volume = min(1, max(0, x))
            shared.player.update(id) { $0.volume = volume }
            shared.tellEngine("evaluate", id: id, text: PageProbes.volume(volume))
        default:
            guard let button = PlayerCall.Button(rawValue: title), entry.call?.enabled(button) == true else { return false }
            shared.tellEngine("mediaAction", id: id, text: title)
        }
        return true
    }
}

extension Shared {
    // MARK: What the engine says

    /// Of the page `id`, whatever window it is in.
    func media(_ command: ShellCommand) -> Bool {
        guard let id = command.id, store.item(id)?.isTab == true else { return false }
        switch command.do {
        case .pageMedia:
            guard let state = command.state.flatMap(Self.session) else { return false }
            follow(id, player.session(id, state, controllable: command.on == true))
        case .pageControls:
            player.controls(id, actions: (command.text ?? "").split(separator: " ").map(String.init), microphone: command.title, camera: command.name)
        case .pictureMinimized:
            player.minimized(id, playing: audible.contains(id))
            follow(id, .read)
        default: return false
        }
        return true
    }

    private static func session(_ name: String) -> PlayerCardSession.State? {
        switch name {
        case "active": .active
        case "ducking": .ducking
        case "suspended": .suspended
        case "inactive": .inactive
        default: nil
        }
    }

    func captures(_ id: UUID, _ on: Bool) {
        if on != capturing.contains(id) { if on { capturing.insert(id) } else { capturing.remove(id) } }
        if store.item(id)?.isTab == true { follow(id, player.captures(id, on)) }
        if !on { quietForLock(id) }
    }

    private func follow(_ id: UUID, _ step: DesktopPlayer.Step) {
        switch step {
        case .nothing: break
        case .read:
            tellEngine("mediaControls", id: id)
            readMedia(id)
            ask(id, "document.querySelector('video') ? 'video' : ''") { [weak self] in
                let video = $0 == "video"
                if let entry = self?.player.entry(id), entry.hasVideo != video { self?.player.update(id) { $0.hasVideo = video } }
            }
        case .endsLater(let n):
            Task { @MainActor [weak self] in
                try? await Task.sleep(for: .seconds(PlayerCardSession.endedDelay))
                self?.player.ended(id, n)
            }
        }
    }

    /// A page's sound started or stopped: its speaker stays two seconds more (AudibleHold).
    func heard(_ id: UUID, _ on: Bool) {
        sleep.heard(id, now: sleepNow)
        if on { quietForLock(id) }
        switch sounds[id, default: .init()].setPlaying(on) {
        case .announce: audible.insert(id)
        case .nothing: break
        case .holdThenQuiet:
            soundTurns += 1
            let turn = soundTurns
            quiets[id] = turn
            Task { @MainActor [weak self] in
                try? await Task.sleep(for: .seconds(AudibleHold.quiet))
                guard let self, quiets[id] == turn, sounds[id]?.quietEnded() == true else { return }
                audible.remove(id)
                sleep.heard(id, now: sleepNow)
            }
        }
    }

    /// The page is no more.
    func mediaGone(_ id: UUID) {
        (sounds[id], quiets[id]) = (nil, nil)
        if audible.contains(id) { audible.remove(id) }
        player.gone(id)
        sharing(id, on: false, instead: false)
    }

    /// Before each state: which tabs are on screen in the windows.
    func settlePlayer() {
        let shown = browsers.values.reduce(into: Set<UUID>()) { all, shell in
            all.formUnion(store.selectedTabID(in: store.focusedSpaceID(window: shell.window), window: shell.window).map(store.paneTabIDs) ?? [])
        }
        player.shows(shown)
        pollMedia()
        for id in sleep.shows(shown, now: sleepNow) { tellEngine("wakePage", id: id) }
    }

    // MARK: What the cards do

    /// The page says first whether it plays (PlayerToggle).
    func togglePlayback(_ id: UUID, cardPlaying: Bool) {
        ask(id, PlayerToggle.script) { [weak self] in self?.play(id, PlayerToggle.op(page: $0, cardPlaying: cardPlaying).rawValue) }
    }

    /// The page's own handler as media keys run it (YouTube and Spotify skip that way), else its media elements.
    func play(_ id: UUID, _ op: String) {
        tellEngine("mediaAction", id: id, text: op, title: awaits { [weak self] handled in
            guard let self, op == "play" || op == "pause" else { return }
            if handled == "true" {
                player.update(id) { $0.playing = op == "play" }
                return readMedia(id)
            }
            ask(id, PageProbes.elements(op)) { [weak self] state in
                self?.player.update(id) { $0.playing = state == "playing" }
                self?.readMedia(id)
            }
        })
    }

    /// Pause All Media (MediaPause): every page that is loaded, and what came of it in a toast.
    func pauseAllMedia(from shell: Shell) {
        let asleep = pages.keys.filter(sleep.isAsleep), targets = pages.keys.filter { !asleep.contains($0) }.sorted { $0.uuidString < $1.uuidString }
        let window = shell.window
        Task { @MainActor [weak self] in
            guard let self else { return }
            var before: [UUID: Bool] = [:], answers: [UUID: MediaPause.EngineAnswer] = [:], left = Set(targets)
            for id in targets {
                before[id] = sounds[id]?.playing == true
                tellEngine("pauseMedia", id: id, title: awaits { text in
                    left.remove(id)
                    let told = (try? JSONSerialization.jsonObject(with: Data(text.utf8))) as? [String: Any]
                    if let told { answers[id] = .init(session: told["session"] as? Bool ?? false, paused: told["paused"] as? Int ?? 0, resisted: told["resisted"] as? Int ?? 0) }
                })
            }
            // The engine answers within 1.5 s; a page that is gone doesn't.
            for _ in 0..<60 where !left.isEmpty { try? await Task.sleep(for: .milliseconds(50)) }
            if !targets.isEmpty { try? await Task.sleep(for: .seconds(MediaPause.checkDelay)) }
            var report = MediaPause.Report<UUID>()
            for id in targets { report.add(id, MediaPause.outcome(answer: answers[id], playingBefore: before[id] == true, playingAfter: sounds[id]?.playing == true)) }
            (windows[window] ?? current)?.toast(report.toast, shows: report.keptPlaying.first { store.item($0)?.isTab == true && !behindLock($0) }, button: true)
        }
    }
}
