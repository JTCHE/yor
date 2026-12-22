import Foundation

/// "Player with artwork" (NowPlayingStyle.island) on Windows and Linux: what a card is told, read and sent for. How it looks is
/// NowPlayingIslandCardView's, whose measures the interface has from here.
public enum DesktopIsland {
    /// The pixels its artwork is loaded at (NowPlayingArtwork), and how many are kept.
    public static let pixels = 112, kept = 24
    /// Between two reads while its cards show (BrowserManager.scheduleMediaPoll).
    public static let poll = 2.0
    /// A read within this of where the clock had it is no news.
    static let drift = 0.75

    /// Skips by `by`, or goes to `to`, in the element NowPlayingMedia.choose picks; "none" without one.
    public static func seek(by: Double, to: Double?) -> String? {
        guard by.isFinite, to?.isFinite ?? true else { return nil }
        return """
        ((by, to) => {
          const list = [...document.querySelectorAll('video,audio')], m = list[\(NowPlayingMedia.choose)(list)];
          if (!m) return 'none';
          m.currentTime = Math.max(0, Math.min(isFinite(m.duration) ? m.duration : Infinity, to ?? m.currentTime + by));
          return 'seeked';
        })(\(by), \(to.map { "\($0)" } ?? "null"))
        """
    }

    public struct Button: Encodable, Equatable, Sendable {
        public var action: String
        public var symbol: String
        /// None: nothing to press.
        public var help: String?
    }

    public struct Clock: Encodable, Equatable, Sendable {
        public var position: Double
        /// None: live.
        public var duration: Double?
        public var rate: Double
        public var playing: Bool
        /// Seconds since 1970.
        public var at: Double
    }

    /// What an island's card has beside a card's.
    public struct Card: Encodable, Equatable, Sendable {
        public var name: String
        public var artist: String?
        /// A picture's address.
        public var artwork: String?
        public var leading: Button
        public var trailing: Button
        public var clock: Clock?

        public init(_ entry: DesktopPlayer.Entry, tabTitle: String, artwork: String?) {
            name = NowPlayingIsland.title(entry.media, tabTitle: tabTitle)
            artist = entry.media.flatMap { $0.artist.isEmpty ? nil : $0.artist }
            self.artwork = artwork
            let sides = NowPlayingIsland.transport(hasPrevious: entry.hasPrevious, hasNext: entry.hasNext, canSeek: NowPlayingIsland.canSeek(entry.media))
            func button(_ t: NowPlayingIsland.Transport) -> Button {
                switch t {
                case .skipBack: .init(action: "skipBack", symbol: "gobackward.15", help: L10n.tr("Back 15 Seconds"))
                case .skipAhead: .init(action: "skipAhead", symbol: "goforward.15", help: L10n.tr("Ahead 15 Seconds"))
                case .previousTrack: .init(action: "previoustrack", symbol: "backward.end.fill", help: entry.hasPrevious ? L10n.tr("Previous Track") : nil)
                case .nextTrack: .init(action: "nexttrack", symbol: "forward.end.fill", help: entry.hasNext ? L10n.tr("Next Track") : nil)
                }
            }
            (leading, trailing) = (button(sides.leading), button(sides.trailing))
            clock = entry.clock.flatMap { c in c.duration.map { .init(position: c.position, duration: $0.isFinite ? $0 : nil, rate: c.rate, playing: c.playing, at: c.readAt) } }
        }
    }

    // MARK: The interface's copy

    static let widths = [130.0, 159, 160, 180, 200, 219, 220, 224, 300]

    /// Where openLayout puts things, for the interface's own to be held to.
    public static var samples: String {
        struct Sample: Encodable { var width: Double; var row: Bool; var height, cover, text, scrubber, button, pitch, centre: Double; var stacked, under, back, volume: Bool; var call, rest: [Double] }
        struct Time: Encodable { var position: Double; var duration: Double?; var elapsed, remaining: String; var fraction: Double }
        struct All: Encodable { var layouts: [Sample]; var times: [Time] }
        let layouts = widths.flatMap { w in [true, false].map { row in
            let f = NowPlayingIsland.openLayout(width: w, progressRow: row), c = NowPlayingIsland.callCentres(f), r = NowPlayingIsland.restCallCentres(width: w)
            return Sample(width: w, row: row, height: f.height, cover: f.cover, text: f.textLeading, scrubber: f.scrubberTop, button: f.button, pitch: f.pitch, centre: f.transportCentre,
                          stacked: f.stacked, under: f.pipUnderClose, back: f.showsBack, volume: f.showsVolume, call: [c.microphone, c.camera], rest: [r.microphone, r.camera])
        } }
        let times = [(0.0, 10.0), (83.4, 208), (3723, 7200), (12, 10)].compactMap { p, d -> Time? in
            guard case .times(let e, let r, let f) = NowPlayingIsland.progress(.init(position: p, duration: d, playing: false, readAt: 0), at: 0) else { return nil }
            return Time(position: p, duration: d, elapsed: e, remaining: r, fraction: f)
        }
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return String(decoding: (try? encoder.encode(All(layouts: layouts, times: times))) ?? Data(), as: UTF8.self) + "\n"
    }
}

extension DesktopPlayer {
    /// The page's answer to NowPlayingMedia.script, `now` in seconds since 1970; the address of the artwork its card shows. A read that
    /// says only that time went by changes nothing: the interface moves the time on itself.
    public mutating func reads(_ id: UUID, _ answer: String, now: Double) -> String? {
        guard let entry = entry(id) else { return nil }
        guard let read = NowPlayingMedia.parse(answer) else {
            if entry.media != nil { update(id) { ($0.media, $0.clock) = (nil, nil) } }
            return nil
        }
        let (media, outside) = read.shown(cardPlaying: entry.playing, outside: entry.outside)
        let clock = media.position.map { NowPlayingClock(position: $0, duration: media.duration, rate: media.rate, playing: !media.paused, readAt: now) }
        var changed = entry
        (changed.media, changed.outside) = (media, outside)
        if let old = entry.clock, let clock, old.duration == clock.duration, old.rate == clock.rate, old.playing == clock.playing, abs(old.position(at: now) - clock.position) < DesktopIsland.drift {
            changed.media?.position = entry.media?.position
        } else {
            changed.clock = clock
        }
        if changed != entry { update(id) { $0 = changed } }
        return media.artworkURL(forPixels: DesktopIsland.pixels)
    }
}

/// The artwork loaded for the cards, by address: the last ones, and those that couldn't be, which aren't asked for again.
public struct DesktopArtworks: Equatable, Sendable {
    private var pictures: [String: String] = [:]
    private var order: [String] = []
    private var asked: Set<String> = []

    public init() {}
    public subscript(_ address: String?) -> String? { address.flatMap { pictures[$0] } }

    /// Whether to load it now.
    public mutating func wants(_ address: String) -> Bool {
        guard let scheme = URL(string: address)?.scheme?.lowercased(), ["https", "http", "data"].contains(scheme) else { return false }
        if asked.count >= 50, !asked.contains(address) { asked = Set(order) }
        return asked.insert(address).inserted
    }

    /// `picture`: a data: address; empty: there is none.
    public mutating func loaded(_ address: String, _ picture: String) {
        guard !picture.isEmpty, pictures.updateValue(picture, forKey: address) == nil else { return }
        order.append(address)
        while order.count > DesktopIsland.kept {
            let old = order.removeFirst()
            pictures[old] = nil
            asked.remove(old)
        }
    }
}
