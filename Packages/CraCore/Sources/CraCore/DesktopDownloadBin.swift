import Foundation

/// The download standing on a window's Library button on Windows and Linux, from its start to half a minute after the last one ends
/// [MainWindowController.putAwayBin, DownloadHistory.checkBins].
public struct DesktopDownloadBin: Equatable, Sendable {
    public private(set) var id: UInt32
    public private(set) var path, name: String
    public private(set) var finished = false
    var started: Date
    /// When a download last stopped running, this one or another.
    var ended: Date?

    public init(_ download: DownloadList.Live, now: Date) {
        (id, path, name, started) = (download.id, download.path, download.name, now)
    }

    /// What Chromium says of a download, this one or another; `ran`: it was running until now.
    public mutating func heard(_ r: DesktopDownloads.Report, ran: Bool, now: Date) {
        let over = r.state == .complete || r.state == .cancelled || r.state == .failed
        if over, ran { ended = now }
        guard r.id == id else { return }
        if !r.path.isEmpty { path = r.path }
        if !r.name.isEmpty { name = r.name }
        if r.state == .complete { finished = true }
    }

    public mutating func renamed(_ files: DesktopDownloads.Renamed) {
        if path == files.from { (path, name) = (files.to, files.to.split(separator: "/").last.map(String.init) ?? files.to) }
    }

    /// In how many seconds to ask again, 0 once it leaves; nil while a paused download holds it, until its next report.
    public func leaves(live: [DownloadList.Live], now: Date) -> Double? {
        if live.contains(where: \.paused) { return nil }
        let first = DownloadTuck.after - now.timeIntervalSince(started)
        if first > 0 { return first }
        if DownloadList.holdsBin(live, now: now) { return 5 }
        return max(0, ended.map { DownloadTuck.after - now.timeIntervalSince($0) } ?? 0)
    }

    /// It is this row of the downloads list.
    public func isRow(_ row: DownloadList.Listed) -> Bool { DownloadBin.hidingTakesBin(row, binID: id, binPath: finished ? path : "") }

    public func running(_ live: [DownloadList.Live]) -> Bool { live.contains { $0.id == id && $0.running } }

    /// The list that showed it closes: only one still running goes back to the button.
    public func returns(_ live: [DownloadList.Live]) -> Bool { DownloadsTrayMotion.returnsToButton(running: running(live)) }
}
