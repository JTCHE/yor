import Foundation

/// What Chromium says was deleted of a profile's history on Linux and Windows, whoever deleted it (its own pages, an extension):
/// `historyDeleted` (engine/chromium/cra_desktop/history.h).
public enum DesktopEngineDeletion: Equatable {
    /// A time of it, which Yor's own history, the suggestions and the archive lose too.
    case range(BrowsingDataClear.Range)
    /// These pages.
    case pages([String])

    /// `folder`: the profile's; a container's has no history of Yor's.
    public init?(folder: String?, title: String?, time: Double?, text: String?) {
        guard let folder, !ChromiumProfileFolder.isContainer(folder) else { return nil }
        let date = time.map(Date.init(timeIntervalSince1970:))
        switch (title, date) {
        case ("all", _): self = .range(.allTime)
        case ("since", let date?): self = .range(.since(date))
        case ("before", let date?): self = .range(.before(date))
        case ("pages", _):
            let urls = (text ?? "").split(separator: "\n").map(String.init)
            guard !urls.isEmpty else { return nil }
            self = .pages(urls)
        default: return nil
        }
    }
}
