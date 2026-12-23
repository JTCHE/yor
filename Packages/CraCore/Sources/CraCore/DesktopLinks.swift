import Foundation

/// The pages the Windows and Linux app opens about itself, in the place of the Mac's (SiteLinks, HelpMenuLinks, ShareCra). No tag says
/// which button opened them. A shared Boost, easel or folder stays a crabrowser.app link: that site draws them, and Cra on the Mac
/// opens the same ones (SharedBoost, EaselShareLink, FolderShareLink).
public enum DesktopLinks {
    public static let site = "https://yorbrowser.com"
    public static let repository = "https://github.com/\(DesktopUpdate.repository)"
    public static let releases = repository + "/releases"
    /// Share Yor with a Friend: the site's page for those who leave Arc, as the Mac's.
    public static let share = site + "/move-from-arc"
    /// What leaves the computer: the command bar's "here".
    public static let privacy = repository + "#privacy"
    public static let cra = "https://crabrowser.app"
    public static let discord = "https://discord.gg/dT5fgt6yVk"
    /// Gifts to whoever makes Yor: the site's page, and the two places it leads to.
    public static let support = site + "/support"
    public static let sponsors = "https://github.com/sponsors/dodolereporter", kofi = "https://ko-fi.com/dodolereporter"

    /// Help's, in HelpMenuLinks' order.
    public static var help: [HelpMenuLinks.Link] {
        [.init(title: L10n.tr("Cra Help"), url: site + "/faq"), .init(title: L10n.tr("Release Notes"), url: nil),
         .init(title: L10n.tr("Report an Issue…"), url: repository + "/issues"),
         .init(title: L10n.tr("Join the Cra Discord…"), url: discord), .init(title: L10n.tr("Star Cra on GitHub"), url: repository),
         .init(title: L10n.tr("Support Yor…"), url: support)]
    }
}

extension L10n {
    /// English the Mac shows as it is in every language, with the app's own name (DesktopBrand).
    public static func named(_ text: String) -> String { catalog.brand?.words(text) ?? text }
}
