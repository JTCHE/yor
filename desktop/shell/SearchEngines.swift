import CraCore
import Foundation
import Observation

#if !canImport(Darwin)

/// The Mac's SearchEngines (Services/SearchEngines.swift) for the command bar and Settings. The Mac reads Chromium's
/// files; here the engine tells its list as it changes (search_engines.cc).
@MainActor
@Observable
final class SearchEngines {
    static let shared = SearchEngines()

    struct Report: Codable {
        var id: Int64
        var name, keyword, url, suggest, icon: String
        var prepopulated: Int
        var replaceable: Bool
        var active, starter: Int
        var guid: String

        var engine: ChromiumSearchEngine {
            .init(id: id, name: name, keyword: keyword, url: url, suggestURL: suggest, faviconURL: icon, prepopulateID: prepopulated,
                  safeForAutoreplace: replaceable, isActive: active, starterPackID: starter, syncGUID: guid)
        }

        init(_ e: ChromiumSearchEngine) {
            (id, name, keyword, url, suggest, icon) = (e.id, e.name, e.keyword, e.url, e.suggestURL, e.faviconURL)
            (prepopulated, replaceable, active, starter, guid) = (e.prepopulateID, e.safeForAutoreplace, e.isActive, e.starterPackID, e.syncGUID)
        }
    }

    var engines: [ChromiumSearchEngine] = []
    var current: ChromiumSearchEngine?
    var spaceTriggers = false
    /// The extension that sets the engine.
    var controller: (id: String, name: String)?
    @ObservationIgnored var asked = false

    func keywords(profilePath: String?) -> [ChromiumSearchEngine] { engines }
    func keywords(profilePath: String?, custom: [CustomSearchEngine]) -> [ChromiumSearchEngine] { CustomSearchEngine.joined(engines, custom) }
    func cachedKeywords(profilePath: String?, onRefresh: (@MainActor () -> Void)? = nil) -> [ChromiumSearchEngine] { engines }
    func warmKeywords(profilePath: String?, onRefresh: (@MainActor () -> Void)? = nil) {}
    func watchKeywords(profilePath: String?, onChange: @escaping @MainActor () -> Void) -> DispatchSourceFileSystemObject? { nil }
    func defaultEngine(profilePath: String?, legacy: SearchEngine) -> ChromiumSearchEngine { current ?? ChromiumSearchEngine(legacy) }
    func withKagiSession(_ engine: ChromiumSearchEngine, profilePath: String?) -> ChromiumSearchEngine { engine }
    func spaceTriggers(profilePath: String?) -> Bool { spaceTriggers }
}
#endif
