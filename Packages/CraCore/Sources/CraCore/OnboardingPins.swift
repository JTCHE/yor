import Foundation

/// A site offered on onboarding's pinned tabs step (Dia's PinnedTabButton).
public struct PinCandidate: Identifiable, Hashable, Sendable {
    public var id: String { host }
    public let host: String
    public let name: String
    public let url: String
    public init(host: String, name: String, url: String) { (self.host, self.name, self.url) = (host, name, url) }
}

/// What that step offers: the sites most visited in the browser imported from, then well-known ones, twelve in all.
public enum OnboardingPins {
    /// Shown unless the favorites grid already has a full row.
    public static func offered(favorites: Int) -> Bool { favorites < 4 }

    /// Dia's pre-pinnable apps (PinnedTabs/Icons/* in its Onboarding bundle).
    public static let presets: [PinCandidate] = [
        PinCandidate(host: "mail.google.com", name: "Gmail", url: "https://mail.google.com/"),
        PinCandidate(host: "calendar.google.com", name: "Calendar", url: "https://calendar.google.com/"),
        PinCandidate(host: "app.slack.com", name: "Slack", url: "https://app.slack.com/"),
        PinCandidate(host: "notion.so", name: "Notion", url: "https://www.notion.so/"),
        PinCandidate(host: "github.com", name: "GitHub", url: "https://github.com/"),
        PinCandidate(host: "figma.com", name: "Figma", url: "https://www.figma.com/"),
        PinCandidate(host: "youtube.com", name: "YouTube", url: "https://www.youtube.com/"),
        PinCandidate(host: "open.spotify.com", name: "Spotify", url: "https://open.spotify.com/"),
        PinCandidate(host: "drive.google.com", name: "Drive", url: "https://drive.google.com/"),
        PinCandidate(host: "docs.google.com", name: "Docs", url: "https://docs.google.com/"),
        PinCandidate(host: "linear.app", name: "Linear", url: "https://linear.app/"),
        PinCandidate(host: "canva.com", name: "Canva", url: "https://www.canva.com/"),
    ]

    /// `visited`: the other browser's sites, most visited first; `existing`: the hosts already in the grid. The first four
    /// visited start ticked.
    public static func candidates(visited: [(host: String, title: String, url: String)], existing: Set<String>) -> (all: [PinCandidate], ticked: Set<String>) {
        var seen = Set<String>()
        var out: [PinCandidate] = []
        for site in visited where out.count < 6 && seen.insert(site.host).inserted && !existing.contains(site.host) {
            out.append(presets.first { $0.host == site.host } ?? PinCandidate(host: site.host, name: name(host: site.host, title: site.title), url: site.url))
        }
        let ticked = Set(out.prefix(4).map(\.host))
        for preset in presets where out.count < 12 && seen.insert(preset.host).inserted { out.append(preset) }
        return (out, ticked)
    }

    /// The start of the page's title when it is short, else the site's own name.
    static func name(host: String, title: String) -> String {
        let start = title.split(whereSeparator: { "|–—-·:".contains($0) }).first.map { $0.trimmingCharacters(in: .whitespaces) } ?? ""
        if !start.isEmpty && start.count <= 18 { return start }
        let base = host.split(separator: ".").dropLast().last.map(String.init) ?? host
        return base.prefix(1).uppercased() + base.dropFirst()
    }
}
