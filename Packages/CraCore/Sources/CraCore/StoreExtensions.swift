import Foundation

/// The extensions another Chromium has from the Chrome Web Store. The Mac copies an extension's folder; the desktop's engine
/// takes one from the store alone, so an import brings each one's page there.
public struct StoreExtension: Equatable, Sendable {
    public let id: String
    public let name: String
    public init(id: String, name: String) { (self.id, self.name) = (id, name) }
    public var page: String { "https://chromewebstore.google.com/detail/\(id)" }
}

public enum StoreExtensions {
    /// kChromeWebstoreUpdateURL's host (extensions/common/extension_urls.cc), which the store writes in each manifest. An extension
    /// of Edge's or Opera's own store has theirs.
    private static let store = "clients2.google.com"

    /// Those of a profile that are on, by name. `preferences`: its Preferences, then its Secure Preferences, where newer
    /// Chromiums keep them (extension_prefs.cc: "path" is relative to Extensions/, with "\\" on Windows). `file` reads one of an
    /// extension's files, by its path in Extensions/.
    public static func installed(preferences: [Data], file: (String) -> Data?) -> [StoreExtension] {
        var all: [String: Any] = [:]
        for data in preferences {
            let settings = (object(data)?["extensions"] as? [String: Any])?["settings"] as? [String: Any]
            all.merge(settings ?? [:]) { _, new in new }
        }
        return all.compactMap { id, value -> StoreExtension? in
            guard isID(id), let one = value as? [String: Any], one["location"] as? Int == 1, one["was_installed_by_default"] as? Bool != true,
                  one["state"] as? Int != 0, (one["disable_reasons"] as? [Any] ?? []).isEmpty, let path = one["path"] as? String else { return nil }
            let folder = path.replacingOccurrences(of: "\\", with: "/")
            guard !folder.hasPrefix("/"), !folder.contains(":"), !folder.split(separator: "/").contains(".."),
                  let manifest = file("\(folder)/manifest.json").flatMap(object), manifest["theme"] == nil, manifest["app"] == nil else { return nil }
            if let update = manifest["update_url"] as? String {
                guard URL(string: update)?.host == store else { return nil }
            } else if one["from_webstore"] as? Bool != true { return nil }
            return StoreExtension(id: id, name: name(manifest, folder: folder, file: file) ?? id)
        }
        .sorted { ($0.name.lowercased(), $0.id) < ($1.name.lowercased(), $1.id) }
    }

    private static func isID(_ id: String) -> Bool { id.utf8.count == 32 && id.utf8.allSatisfy { (97...112).contains($0) } }

    private static func object(_ data: Data) -> [String: Any]? { (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] }

    private static func name(_ manifest: [String: Any], folder: String, file: (String) -> Data?) -> String? {
        guard let name = manifest["name"] as? String, name.hasPrefix("__MSG_"), name.hasSuffix("__") else { return manifest["name"] as? String }
        let key = name.dropFirst(6).dropLast(2).lowercased()
        for locale in [manifest["default_locale"] as? String, "en", "en_US"].compactMap({ $0 }) where !locale.contains("/") && !locale.contains("..") {
            let words = file("\(folder)/_locales/\(locale)/messages.json").flatMap(object)
            if let word = words?.first(where: { $0.key.lowercased() == key })?.value as? [String: Any], let text = word["message"] as? String { return text }
        }
        return nil
    }
}
