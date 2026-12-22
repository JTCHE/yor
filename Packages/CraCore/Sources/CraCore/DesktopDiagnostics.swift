import Foundation

/// About, Help ▸ Troubleshooting ▸ Copy Cra Info and Export Diagnostics… on Windows and Linux (AppDelegate.appInfo,
/// SystemAboutPage, Diagnostics).
public struct DesktopDiagnostics: Sendable {
    /// "0.1.0-alpha.3", nil for a build that has none.
    public var version: String?
    /// Chromium's; nil until the engine has said.
    public var engine: String?
    /// The computer's system: "Ubuntu 24.04.1 LTS".
    public var system: String

    public init(version: String?, engine: String?, system: String = ProcessInfo.processInfo.operatingSystemVersionString) {
        (self.version, self.engine, self.system) = (version, engine, system)
    }

    public var name: String { version.map { L10n.tr("Cra \($0)") } ?? L10n.tr("Cra") }
    public var engineLabel: String { engine.map(EngineVersion.label) ?? "" }
    /// A click on the version.
    public var line: String { DesktopBrand.yor.words(CraVersion.line(short: version ?? "dev", build: "", engine: engineLabel)) }
    /// Copy Cra Info.
    public var info: String { ["Yor \(version ?? "dev")", engineLabel, system].filter { !$0.isEmpty }.joined(separator: "\n") }

    /// What the zip says of Cra and this computer.
    public struct Facts: Sendable {
        public var memory: UInt64, cores: Int, program: String, minutes: Int
        public var spaces: Int, profiles: Int, tabs: Int
        /// "uBlock Origin 1.62 [id]".
        public var extensions: [String]
        public init(memory: UInt64, cores: Int, program: String, minutes: Int, spaces: Int, profiles: Int, tabs: Int, extensions: [String]) {
            (self.memory, self.cores, self.program, self.minutes, self.spaces, self.profiles, self.tabs, self.extensions) = (memory, cores, program, minutes, spaces, profiles, tabs, extensions)
        }
    }

    public func summary(_ facts: Facts, settings: AppSettings) -> String {
        ([info, "\(facts.memory >> 30) GB, \(facts.cores) cores", "Running from: \(facts.program)", "Up for: \(facts.minutes) min (Yor)", "",
          "Spaces: \(facts.spaces), profiles: \(facts.profiles), tabs: \(facts.tabs)", "", "Settings:"] + Self.lines(settings)
            + ["", "Extensions:"] + facts.extensions.map { "  " + $0 }).joined(separator: "\n") + "\n"
    }

    /// Switches, numbers and choices as they are; a list the person made is counted, not named, and their name is left out.
    static func lines(_ settings: AppSettings) -> [String] {
        guard let data = try? JSONEncoder().encode(settings), let all = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return [] }
        return all.keys.sorted().compactMap { key in
            if key == "memberName" { return nil }
            return switch all[key] {
            case let list as [Any]: "  \(key): \(list.count) of them"
            case let map as [String: Any]: "  \(key): \(map.count) of them"
            case let value?: "  \(key): \(value)"
            case nil: nil
            }
        }
    }

    /// A page on screen; nil hosts: an incognito window's.
    public struct Page: Sendable {
        public var id: UUID, host: String?, loading: Bool
        public init(id: UUID, host: String?, loading: Bool) { (self.id, self.host, self.loading) = (id, host, loading) }
    }

    /// pages.txt: one list for each window.
    public static func pages(_ windows: [[Page]]) -> String {
        windows.enumerated().map { n, pages in
            "Window \(n + 1): \(pages.count) pages on screen\n" + pages.map { "  \($0.id.uuidString.prefix(8)): \($0.host ?? "(incognito)"), loading=\($0.loading)\n" }.joined()
        }.joined(separator: "\n")
    }

    /// The folder in the zip, and the zip's name without its end.
    public static func folder(_ now: Date, zone: TimeZone = .current) -> String {
        let f = DateFormatter()
        (f.locale, f.timeZone, f.dateFormat) = (Locale(identifier: "en_US_POSIX"), zone, "yyyy-MM-dd HH.mm")
        return "Yor Diagnostics \(f.string(from: now))"
    }

    /// The zip: every text without addresses, the home folder and, with `sites` (Hide site names), without the sites.
    public static func zip(_ files: [(name: String, text: String)], in folder: String, home: String, hiding sites: [String]?) -> Data {
        // Windows' folder is also written with the "/" of a path of Cra's.
        let homes = Set([home, home.replacingOccurrences(of: "\\", with: "/"), home.replacingOccurrences(of: "\\", with: "\\\\")])
        var names = sites.map { SiteNames(hosts: $0) }
        return ZipFile.stored(files.map { file in
            var text = homes.reduce(file.text) { DiagnosticsRedaction.redact($0, home: $1) }
            if names != nil { text = names!.apply(text) }
            return ("\(folder)/\(file.name)", Data(text.utf8))
        })
    }
}

/// A zip of files as they are, uncompressed: every system opens it, and nothing here can compress.
public enum ZipFile {
    public static func stored(_ files: [(name: String, data: Data)]) -> Data {
        var out = Data(), list = Data()
        func put(_ into: inout Data, _ values: [(UInt32, Int)]) {
            for (value, bytes) in values { for n in 0..<bytes { into.append(UInt8(truncatingIfNeeded: value >> (8 * UInt32(n)))) } }
        }
        for (name, data) in files {
            let start = UInt32(out.count), path = Data(name.utf8), size = UInt32(data.count)
            // Version 2.0, UTF-8 names, stored, 1 January 1980.
            let common: [(UInt32, Int)] = [(20, 2), (0x800, 2), (0, 2), (0, 2), (0x21, 2), (crc(data), 4), (size, 4), (size, 4), (UInt32(path.count), 2), (0, 2)]
            put(&out, [(0x0403_4B50, 4)] + common)
            out += path + data
            put(&list, [(0x0201_4B50, 4), (20, 2)] + common + [(0, 2), (0, 2), (0, 2), (0, 4), (start, 4)])
            list += path
        }
        let start = UInt32(out.count), count = UInt32(files.count)
        out += list
        put(&out, [(0x0605_4B50, 4), (0, 2), (0, 2), (count, 2), (count, 2), (UInt32(list.count), 4), (start, 4), (0, 2)])
        return out
    }

    private static let table: [UInt32] = (0..<256).map { n in (0..<8).reduce(UInt32(n)) { c, _ in c & 1 == 1 ? 0xEDB8_8320 ^ (c >> 1) : c >> 1 } }
    static func crc(_ data: Data) -> UInt32 { ~data.reduce(~UInt32(0)) { table[Int(($0 ^ UInt32($1)) & 0xFF)] ^ ($0 >> 8) } }
}
