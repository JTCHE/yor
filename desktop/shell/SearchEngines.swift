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

    /// A profile's own, from its engine.
    struct Known {
        var engines: [ChromiumSearchEngine] = []
        var current: ChromiumSearchEngine?
        var spaceTriggers = false
        /// The extension that sets the engine.
        var controller: (id: String, name: String)?
        var asked = false
        /// It told its list.
        var loaded = false
    }

    /// By the profile's folder.
    var known: [String: Known] = [:]
    /// Has the engine load a profile, which tells its list then.
    @ObservationIgnored var load: @MainActor (String) -> Void = { _ in }
    @ObservationIgnored private var waiting: [String: @MainActor () -> Void] = [:]

    static func folder(_ profilePath: String?) -> String { profilePath.map { URL(fileURLWithPath: $0).lastPathComponent } ?? "Default" }
    func of(_ profilePath: String?) -> Known { known[Self.folder(profilePath)] ?? Known() }

    func told(_ folder: String, _ change: (inout Known) -> Void) {
        change(&known[folder, default: Known()])
        waiting.removeValue(forKey: folder)?()
    }

    func keywords(profilePath: String?) -> [ChromiumSearchEngine] { of(profilePath).engines }
    func keywords(profilePath: String?, custom: [CustomSearchEngine]) -> [ChromiumSearchEngine] { CustomSearchEngine.joined(keywords(profilePath: profilePath), custom) }
    func cachedKeywords(profilePath: String?, onRefresh: (@MainActor () -> Void)? = nil) -> [ChromiumSearchEngine] {
        warmKeywords(profilePath: profilePath, onRefresh: onRefresh)
        return keywords(profilePath: profilePath)
    }
    /// Loads the list of a profile no page has loaded yet.
    func warmKeywords(profilePath: String?, onRefresh: (@MainActor () -> Void)? = nil) {
        let folder = Self.folder(profilePath)
        guard profilePath != nil, known[folder]?.loaded != true else { return }
        let asked = waiting[folder] != nil
        waiting[folder] = onRefresh ?? waiting[folder] ?? {}
        if !asked { load(folder) }
    }
    func watchKeywords(profilePath: String?, onChange: @escaping @MainActor () -> Void) -> DispatchSourceFileSystemObject? { nil }
    func defaultEngine(profilePath: String?, legacy: SearchEngine) -> ChromiumSearchEngine { of(profilePath).current ?? ChromiumSearchEngine(legacy) }
    func withKagiSession(_ engine: ChromiumSearchEngine, profilePath: String?) -> ChromiumSearchEngine { engine }
    func spaceTriggers(profilePath: String?) -> Bool { of(profilePath).spaceTriggers }
}
#endif
