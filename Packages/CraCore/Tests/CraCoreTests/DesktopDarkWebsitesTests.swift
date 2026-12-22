import Testing
@testable import CraCore

struct DesktopDarkWebsitesTests {
    @Test func theEnginesPlan() {
        var settings = AppSettings()
        #expect(DesktopDarkWebsites.json(settings.adaptiveDarkPlan(macDark: false)) == #"{"dark":false,"everywhere":false,"light":[],"sites":{}}"#)
        settings.darkenWebsites = true
        settings.toggleAdaptiveDarkWebsite(url: "https://www.one.test/a")
        settings.lightWebsiteList.append(.init(host: "two.test", includesSubdomains: false))
        #expect(DesktopDarkWebsites.json(settings.adaptiveDarkPlan(macDark: true)) == #"{"dark":true,"everywhere":true,"light":["one.test"],"sites":{"two.test":false}}"#)
    }

    @Test func whereTheSitesRowIs() {
        var settings = AppSettings()
        func offers(_ url: String, dark: Bool) -> Bool { DesktopDarkWebsites.offersSite(url, settings: settings, systemDark: dark) }
        #expect(offers("https://one.test/", dark: true) && !offers("https://one.test/", dark: false) && !offers("chrome://settings", dark: true))
        settings.websiteAppearance = .dark
        #expect(offers("https://one.test/", dark: false))
        settings.websiteAppearance = .light
        #expect(!offers("https://one.test/", dark: true))
        settings.darkenWebsites = true
        #expect(offers("https://one.test/", dark: true))
    }

    /// The same sheet as "Always keep these sites active", on its own list.
    @Test func sitesKeptLight() throws {
        var settings = AppSettings()
        settings.darkenWebsites = true
        func row() -> DesktopSettings.Row? { DesktopSettings.sections(.pages, settings).flatMap(\.rows).first { $0.id == "lightWebsites" } }
        #expect(row()?.detail == "These sites stay light.")
        #expect(DesktopKeepActive.act(.add("*.one.test"), on: .light, in: &settings))
        #expect(DesktopKeepActive.act(.add(" "), on: .light, in: &settings) && DesktopKeepActive.act(.close, on: .light, in: &settings))
        #expect(settings.lightWebsites?.map(\.host) == ["one.test"] && settings.keepActiveSites.isEmpty)
        #expect(row()?.detail == "These sites stay light. 1 site listed.")
        let sheet = DesktopKeepActive(settings, list: .light, addresses: ["https://a.one.test/", "https://two.test/"])
        #expect(sheet.title == "Sites kept light" && sheet.open == ["two.test"] && sheet.sites.map(\.host) == ["one.test"])
        #expect(DesktopKeepActive.act(.remove(try #require(sheet.sites.first?.id)), on: .light, in: &settings) && settings.lightWebsites == nil)
        settings.darkenWebsites = false
        #expect(row() == nil)
    }
}
