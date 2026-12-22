import CraCore
import Foundation

/// "Dark websites" (Services/DarkWebsitesSetting.swift): Blink darkens the pages the engine's plan names.
extension Shared {
    /// Told as it changes; an engine that never darkened a page is told nothing.
    func watchDarkWebsites() {
        let none = AdaptiveDarkPolicy.Plan()
        watch({ shared in
            var plan = shared.store.settings.adaptiveDarkPlan(macDark: shared.systemDark)
            if !plan.everywhere, plan.sites.isEmpty { plan = none }
            return plan
        }, last: none) { [weak self] plan in self?.tellEngine("darkWebsites", text: DesktopDarkWebsites.json(plan)) }
    }
}

extension Shell {
    var offersDarkSite: Bool { DesktopDarkWebsites.offersSite(shownURL, settings: store.settings, systemDark: systemDark) }

    /// The Site Control Center's row and "Dark Website for This Site".
    func toggleDarkSite() {
        if offersDarkSite { store.settings.toggleAdaptiveDarkWebsite(url: shownURL) }
    }
}
