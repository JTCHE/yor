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
            // Through the page's own network, without its cookies.
            tellEngine("mediaArtwork", id: id, text: address, title: awaits { [weak self] picture in self?.artworks.loaded(address, picture) })
        }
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
