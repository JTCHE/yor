import Foundation

/// Which icons came or changed on Windows and Linux, where Chromium keeps them: a row's picture has the turns of its tab, its host
/// and its profile in its address, so that it alone is asked for again (Favicon.svelte). A page's icon is its tab's first and its
/// host's after, as in FaviconKey's chain.
public struct DesktopIconTurns: Equatable, Sendable {
    /// By a tab's id, a host or a profile's folder. Never the same number twice.
    public private(set) var turns: [String: Int] = [:]
    private var count = 0
    private var seen: [String: String] = [:]

    public init() {}

    private mutating func turn(_ key: String) {
        count += 1
        turns[key] = count
    }

    /// The page of `tab` has the icon `print`. An incognito one is its own tab's alone: other windows don't hear of its site.
    public mutating func shows(_ tab: UUID, url: String, print: String, incognito: Bool) {
        turn(tab.uuidString)
        guard !incognito, let host = FaviconKey.key(for: url), seen[host] != print else { return }
        seen[host] = print
        turn(host)
    }

    /// Chromium was given icons for these pages: an import's, or a site's never opened.
    public mutating func taken(_ pages: [String]) {
        for host in Set(pages.compactMap(FaviconKey.key(for:))).sorted() { turn(host) }
    }

    /// The tab's page went, and with it an icon only it had.
    public mutating func gone(_ tab: UUID) { turns[tab.uuidString] = nil }

    /// A profile loaded, whose icons couldn't be read before.
    public mutating func loaded(profile: String) { if turns[profile] == nil { turn(profile) } }
}

extension SiteIcon {
    /// What a browser of ours can draw of an icon another kept, by its first bytes: one of `imageTypes`, or an SVG; nil for the rest.
    public static func mediaType(of data: Data) -> String? {
        let head = [UInt8](data.prefix(12))
        func has(_ bytes: [UInt8], at: Int = 0) -> Bool { head.count >= at + bytes.count && Array(head[at..<at + bytes.count]) == bytes }
        if has([0x89, 0x50, 0x4E, 0x47]) { return "image/png" }
        if has([0xFF, 0xD8, 0xFF]) { return "image/jpeg" }
        if has(Array("GIF8".utf8)) { return "image/gif" }
        if has(Array("RIFF".utf8)), has(Array("WEBP".utf8), at: 8) { return "image/webp" }
        if has([0, 0, 1, 0]) { return "image/x-icon" }
        if has(Array("BM".utf8)) { return "image/bmp" }
        return isSVG(data) ? "image/svg+xml" : nil
    }
}
