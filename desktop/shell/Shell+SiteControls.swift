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
    /// Capture's.
    var captureKeys: String?

    struct Setting: Encodable, Equatable {
        var id: String
        var title: String
        var detail: String
        var on: Bool
    }
}

extension Shell {
    var shownURL: String { littleHidden ? "" : littlePage?.url ?? shownPeek?.url ?? store.selectedTabID.flatMap { store.item($0)?.tab?.url } ?? "" }

    private var siteSettings: [SiteControlsState.Setting] {
        guard let blocks = blocksHere else { return [] }
        let pictures = store.settings.allowsAutoPictureInPicture(url: shownURL)
        let developer = store.settings.isDeveloperMode(url: shownURL)
        var rows: [SiteControlsState.Setting] = [.init(id: "developerMode", title: L10n.tr("Developer Mode"), detail: developer ? L10n.tr("On") : L10n.tr("Off"), on: developer),
                .init(id: "blocking", title: L10n.tr("Ad Blocking"), detail: blocks ? L10n.tr("On") : L10n.tr("Off · Reload page"), on: blocks)]
        if store.settings.showsAutoPictureInPicture(url: shownURL) {
            rows.append(.init(id: "autoPictureInPicture", title: L10n.tr("Automatic Picture-In-Picture"), detail: pictures ? L10n.tr("Allowed") : L10n.tr("Blocked"), on: pictures))
        }
        if offersDarkSite {
            let dark = store.settings.darkensSite(url: shownURL)
            rows.append(.init(id: "darkWebsite", title: L10n.tr("Dark Website"), detail: dark ? L10n.tr("On") : L10n.tr("Off"), on: dark))
        }
        return rows
    }

    var siteControlsState: SiteControlsState? {
        guard siteControls, !developerExtensions else { return nil }
        let theme = store.space(store.focusedSpaceID)?.theme.resolved(systemDark: shownDark)
        return .init(tiles: extensions.tiles, more: DesktopExtensions.more(boosts: canBoost),
                     settings: siteSettings, canBoost: canBoost, boosts: canBoost ? DesktopBoosts.onSite(shownURL, BoostStore.shared.boosts) : [],
                     secure: ConnectionSecurity.isSecure(url: shownURL, status: shownPage.flatMap { connections[$0] }),
                     certificate: shownPage.flatMap { connections[$0] }?.secureConnection == true ? true : nil,
                     accent: SiteControlCenterTones.lightAccent(themeColor: theme.flatMap { $0.accent ?? $0.colors.first }).map(DesktopPalette.css),
                     captureKeys: shortcut("capturePage")?.display)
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

    var controlsOrigin: SiteControlCenterOrigin {
        let space = store.focusedSpaceID(window: window)
        return .init(space: space, tab: store.selectedTabID(in: space, window: window))
    }

    /// It is its tab's: another one shuts it (#2565).
    func settleSiteControls() {
        guard siteControls, let opened = siteControlsOrigin, opened != controlsOrigin else { return }
        siteControls = false
        extensions.picker = nil
    }

    private func closeOrOpenSiteControls() {
        siteControls.toggle()
        extensions.picker = nil
    }

    /// The command bar's "Extension: <name>" (ExtensionCommand): as a click on its button.
    func run(extensionCommand id: String) -> Bool {
        guard let id = ExtensionCommand.extensionID(commandID: id) else { return false }
        order("runExtension", text: id)
        return true
    }

    func icon(ofCommand kind: SuggestionKind) -> String? {
        guard case .command(let id) = kind, let id = ExtensionCommand.extensionID(commandID: id) else { return nil }
        return extensions.reports.first { $0.id == id }?.icon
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
            let had = Set(extensions.reports.map(\.id))
            extensions.reports = found
            if had != Set(found.map(\.id)) { shared.extensionsChanged() }
        case .popupMoved:
            guard let x = command.x, let y = command.y else { return false }
            shared.extensionLook.offset = (shared.extensionLook.offset ?? .init()).dropped(x: x, y: y)
        case .popupShown: popupShown = command.on == true
        case .siteControls:
            guard let on = command.on else { return false }
            siteControls = on
            extensions.picker = nil
        // From the interface: `title` done to the extension `url`.
        case .extensionAct:
            guard let id = command.url, let action = command.title, extensions.reports.contains(where: { $0.id == id }) else { return false }
            if action == "pin" || action == "moveOnto" {
                // `text`: the pin whose place it takes.
                if action == "pin" { extensions.togglePin(id) } else { guard let onto = command.text, extensions.movePin(id, onto: onto) else { return false } }
                shared.pinsFile.save(extensions.pins)
                for other in shared.windows.values where other !== self { other.extensions.pins = extensions.pins }
                return true
            }
            if action.hasPrefix(DesktopExtensionIcon.action) { return change(iconOf: id, action, picture: command.path) }
            siteControls = false
            switch action {
            case "run": order("runExtension", text: id)
            case "options": order("extensionOptions", text: id)
            case "remove":
                guard let name = extensions.reports.first(where: { $0.id == id })?.name else { return false }
                ask(.removeExtension(name)) { [weak self] n, _ in if n == 0 { self?.order("removeExtension", text: id) } }
            case _ where action.hasPrefix(DesktopExtensions.ownAction): shared.order("extensionItem", text: id, title: String(action.dropFirst(DesktopExtensions.ownAction.count)), in: window)
            case _ where action.hasPrefix(DesktopExtensions.accessAction): shared.order("extensionAccess", text: id, title: String(action.dropFirst(DesktopExtensions.accessAction.count)), in: window)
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
            if action == "developerMode" {
                store.settings.toggleDeveloperMode(url: shownURL)
                return true
            }
            siteControls = false
            if action.hasPrefix("refresh:") { return refresh(as: String(action.dropFirst(8))) }
            return act(site: action)
        default: return false
        }
        return true
    }

    private func act(site action: String) -> Bool {
        switch action {
        case "share", "capturePage", "captureFullPage": perform(action)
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
