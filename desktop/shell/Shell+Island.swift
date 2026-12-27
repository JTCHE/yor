import CraCore
import Foundation

/// What the player with artwork reads of the pages it has cards for, and its skips (BrowserManager.refreshMediaInfo, seekMedia).
extension Shared {
    private var island: Bool { store.settings.nowPlayingStyle == .island }

    /// The title, the artist, the time and the artwork: Arc's cards read nothing.
    func readMedia(_ id: UUID) {
        guard island, player.entry(id) != nil else { return }
        ask(id, NowPlayingMedia.script) { [weak self] answer in
            guard let self, let address = player.reads(id, answer, now: Date().timeIntervalSince1970), artworks.wants(address) else { return }
            load(artwork: address, of: id)
        }
    }

    /// Through the page's own network, without its cookies.
    func load(artwork address: String, of id: UUID) {
        tellEngine("mediaArtwork", id: id, text: address, title: awaits { [weak self] picture in self?.artworks.loaded(address, picture) })
    }

    /// Every two seconds while its cards show; nothing waits otherwise.
    func pollMedia() {
        guard !readsMedia, island, store.settings.sidebarPlayer, !player.shown(playerOn: true).isEmpty else { return }
        readsMedia = true
        Task { @MainActor [weak self] in
            // The setting may have been chosen just now.
            self?.player.shown(playerOn: true).filter { $0.media == nil }.forEach { self?.readMedia($0.id) }
            try? await Task.sleep(for: .seconds(DesktopIsland.poll))
            guard let self else { return }
            readsMedia = false
            for entry in player.shown(playerOn: store.settings.sidebarPlayer) { readMedia(entry.id) }
            pollMedia()
        }
    }

    /// In the page's element, else by its own seek handler (audio it never put in the document).
    func seek(_ id: UUID, by: Double = 0, to: Double? = nil) {
        guard let script = DesktopIsland.seek(by: by, to: to) else { return }
        ask(id, script) { [weak self] answer in
            guard let self else { return }
            guard answer == "none", by != 0 else { return readMedia(id) }
            tellEngine("mediaAction", id: id, text: by < 0 ? "seekbackward" : "seekforward", title: awaits { [weak self] _ in self?.readMedia(id) })
        }
    }
}

/// "Artwork gradient" on Arc's cards, which read nothing else: the cover of each one in sight in the open stack (CompactPlayerArtwork).
extension Shell {
    private var wantsCovers: Bool { store.settings.nowPlayingArtworkGradient && store.settings.nowPlayingStyle == .arc }

    func readCovers(of ids: [UUID]) {
        for id in hand.covers.show(wantsCovers ? Set(ids) : []) { readCover(id) }
        pollCovers()
    }

    private func readCover(_ id: UUID) {
        guard wantsCovers, let entry = shared.player.entry(id), entry.call == nil, let request = hand.covers.beginRead(id) else { return }
        shared.ask(id, NowPlayingMedia.artworkScript) { [weak self] answer in
            let url = NowPlayingMedia.parse(answer)?.artworkURL(forPixels: DesktopIsland.pixels)
            guard let self, hand.covers.receive(url, for: id, request: request), let url, shared.artworks.wants(url) else { return }
            shared.load(artwork: url, of: id)
        }
    }

    /// As often as the player with artwork reads, while they are in sight.
    private func pollCovers() {
        guard !hand.readsCovers, !hand.covers.visible.isEmpty else { return }
        hand.readsCovers = true
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(DesktopIsland.poll))
            guard let self else { return }
            hand.readsCovers = false
            hand.covers.visible.forEach(readCover)
            pollCovers()
        }
    }
}
