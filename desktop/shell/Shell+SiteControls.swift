import CraCore
import Foundation

/// The Site Control Center (UI/SiteControlCenter.swift), while it is open.
struct SiteControlsState: Encodable, Equatable {
    var tiles: [DesktopExtensions.Tile]
    var more: [[DesktopExtensions.MenuItem]]
    /// Settings: a switch for this site each.
    var settings: [Setting]
    /// The page takes a boost; the site's own.
    var canBoost: Bool
    var boosts: [DesktopBoosts.Row]
    var secure: Bool
    /// The page came with a certificate to show.
    var certificate: Bool?
    /// The pinned badge and the picker's ring on a light popover (SiteControlCenterTones); nil without a theme colour.
    var accent: String?

    struct Setting: Encodable, Equatable {
        var id: String
        var title: String
        var detail: String
        var on: Bool
    }
}

extension Shell {
    var shownURL: String { littlePage?.url ?? shownPeek?.url ?? store.selectedTabID.flatMap { store.item($0)?.tab?.url } ?? "" }

    private var siteSettings: [SiteControlsState.Setting] {
        guard let blocks = blocksHere else { return [] }
        let pictures = store.settings.allowsAutoPictureInPicture(url: shownURL)
        var rows: [SiteControlsState.Setting] = [.init(id: "blocking", title: L10n.tr("Ad Blocking"), detail: blocks ? L10n.tr("On") : L10n.tr("Off · Reload page"), on: blocks),
                .init(id: "autoPictureInPicture", title: L10n.tr("Automatic Picture-In-Picture"), detail: pictures ? L10n.tr("Allowed") : L10n.tr("Disabled"), on: pictures)]
        if offersDarkSite {
            let dark = store.settings.darkensSite(url: shownURL)
            rows.append(.init(id: "darkWebsite", title: L10n.tr("Dark Website"), detail: dark ? L10n.tr("On") : L10n.tr("Off"), on: dark))
        }
        return rows
    }

    var siteControlsState: SiteControlsState? {
        guard siteControls else { return nil }
        let theme = store.space(store.focusedSpaceID)?.theme.resolved(systemDark: shownDark)
        return .init(tiles: extensions.tiles, more: DesktopExtensions.more(boosts: canBoost),
                     settings: siteSettings, canBoost: canBoost, boosts: canBoost ? DesktopBoosts.onSite(shownURL, BoostStore.shared.boosts) : [],
                     secure: ConnectionSecurity.isSecure(url: shownURL, status: shownPage.flatMap { connections[$0] }),
                     certificate: shownPage.flatMap { connections[$0] }?.secureConnection == true ? true : nil,
                     accent: SiteControlCenterTones.lightAccent(themeColor: theme.flatMap { $0.accent ?? $0.colors.first }).map(DesktopPalette.css))
    }

    /// The shortcut: `held`, its Ctrl.
    func openExtensions(held: Bool) {
        switch ExtensionPicker.press(commandHeld: held, picking: extensions.picker != nil) {
        case .step: extensions.picker?.press()
        case .toggle: closeOrOpenSiteControls()
        case .openPicking:
            guard !siteControls else { return closeOrOpenSiteControls() }
            siteControls = true
            extensions.picker = ExtensionPicker()
        }
    }

    private func closeOrOpenSiteControls() {
        siteControls.toggle()
        extensions.picker = nil
    }

    /// Ctrl let go: the ringed extension runs, as a click on its tile does.
    func finishPicking() {
        guard extensions.picker != nil else { return }
        let picked = extensions.picked
        extensions.picker = nil
        siteControls = false
        if let picked { order("runExtension", text: picked) }
    }

    func run(siteControls command: ShellCommand) -> Bool {
        switch command.do {
        // From the engine: every extension that is on, for the page shown now.
        case .extensions:
            guard let found = command.extensions else { return false }
            extensions.reports = found
        case .siteControls:
            guard let on = command.on else { return false }
            siteControls = on
            extensions.picker = nil
        // From the interface: `title` done to the extension `url`.
        case .extensionAct:
            guard let id = command.url, let action = command.title, extensions.reports.contains(where: { $0.id == id }) else { return false }
            if action == "pin" {
                extensions.togglePin(id)
                shared.pinsFile.save(extensions.pins)
                for other in shared.windows.values where other !== self { other.extensions.pins = extensions.pins }
                return true
            }
            siteControls = false
            switch action {
            case "run": order("runExtension", text: id)
            case "options": order("extensionOptions", text: id)
            case "remove":
                guard let name = extensions.reports.first(where: { $0.id == id })?.name else { return false }
                ask(.removeExtension(name)) { [weak self] n, _ in if n == 0 { self?.order("removeExtension", text: id) } }
            default:
                guard let page = DesktopExtensions.page(action, id: id) else { return false }
                store.createTab(url: page)
            }
        case .siteAct:
            guard let action = command.title else { return false }
            // A switch leaves the panel open.
            if action == "blocking" { return toggleBlocking() }
            if action == "darkWebsite" {
                toggleDarkSite()
                return true
            }
            if action == "autoPictureInPicture" {
                store.settings.toggleAutoPictureInPicture(url: shownURL)
                return true
            }
            siteControls = false
            return act(site: action)
        default: return false
        }
        return true
    }

    private func act(site action: String) -> Bool {
        switch action {
        case "copyURL": perform("copyURL")
        case "certificate": order("showCertificate", id: shownPage)
        case "clearCache": clear(.cache)
        case "clearCookies": clear(.cookies)
        case "clearSiteData": clear(.siteData)
        case "newBoost": openBoost()
        case "manageBoosts": openLibrary(.boosts, toggle: false)
        case "manageExtensions": store.createTab(url: DesktopExtensions.managePage)
        case "addExtension": store.createTab(url: DesktopExtensions.webStore)
        case "allSiteSettings":
            guard let page = SiteSettingsPage.url(for: shownURL) else { break }
            // Over the page; a Peek's own waits on its tab (#1815).
            if little == nil, let tab = store.selectedTabID, SiteSettingsPage.opensInPeek(fromPeek: shownPeek != nil) { _ = openPeek(page, from: tab) } else { store.createTab(url: page) }
        default: return false
        }
        return true
    }

    /// The Mac's own plan (SiteData.swift): a DevTools call on the page, then its reload.
    func clear(_ kind: SiteDataClearing.Kind) {
        guard let tab = shownPage, let plan = SiteDataClearing.plan(kind, address: shownURL) else { return }
        struct Told: Encodable { var method: String; var params: [String: String]; var hard: Bool }
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        guard let json = try? encoder.encode(Told(method: plan.call.method, params: plan.call.params, hard: plan.reload == .ignoringCache)) else { return }
        order("clearData", id: tab, text: String(decoding: json, as: UTF8.self))
    }
}
