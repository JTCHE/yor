import CraEngine
import Foundation

/// The command bar's search of Chromium's history (Services/ChromiumHistory.swift): an order to the engine, which
/// answers with historyFound.
extension Shell {
    struct FoundPage: Decodable {
        var url: String
        var title: String
        var visitCount: Int
        var lastVisit: Double
    }

    func historyFound(_ id: UUID, _ pages: [FoundPage]) -> Bool {
        guard let search = shared.historySearch, search.id == id else { return false }
        shared.historySearch = nil
        search.done(pages.map { ["url": $0.url, "title": $0.title, "visitCount": NSNumber(value: $0.visitCount),
                                 "lastVisit": NSNumber(value: $0.lastVisit)] })
        return true
    }
}

extension Shared {
    func connectHistory() {
        CraEngineRuntime.searches = { [weak self] text, count, done in
            MainActor.assumeIsolated {
                guard let self, let shell = self.current else { return done([]) }
                let id = UUID()
                // ChromiumHistory drops the answer to any search but its last.
                self.historySearch = (id, done)
                shell.order("searchHistory", id: id, text: text, n: count)
            }
        }
        CraEngineRuntime.deletes = { [weak self] url in
            MainActor.assumeIsolated { self?.current?.order("deleteHistory", text: url) }
            return true
        }
    }
}
