import Foundation

/// Dark websites on Windows and Linux: what the engine is told, and where the Site Control Center has its row.
public enum DesktopDarkWebsites {
    /// `{"dark":…,"everywhere":…,"light":[hosts with their subdomains],"sites":{host: dark}}` (cra_desktop/dark_websites.cc).
    public static func json(_ plan: AdaptiveDarkPolicy.Plan) -> String {
        struct Told: Encodable {
            var dark, everywhere: Bool
            var light: [String]
            var sites: [String: Bool]
        }
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        let told = Told(dark: plan.dark, everywhere: plan.everywhere, light: plan.lightSubdomainHosts, sites: plan.sites)
        return (try? encoder.encode(told)).map { String(decoding: $0, as: UTF8.self) } ?? "{}"
    }

    /// Whether the site of `url` can be drawn dark now: a web page, with the switch on or the pages in the dark (SiteControlCenter).
    public static func offersSite(_ url: String, settings: AppSettings, systemDark: Bool) -> Bool {
        AdaptiveDarkPolicy.siteHost(of: url) != nil && (settings.darkenWebsites || settings.websiteAppearance.pagesDark(macDark: systemDark))
    }
}
