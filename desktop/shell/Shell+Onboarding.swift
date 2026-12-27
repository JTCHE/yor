import AppKit
import CraCore
import Foundation
import Observation

/// The first launch (OnboardingSteps.swift): the steps around the import, in the same window.
struct OnboardingState: Encodable {
    struct Pin: Encodable { var host: String; var name: String; var icon: String?; var on: Bool }
    struct Layout: Encodable { var id: String; var title: String; var detail: String }
    /// The intro plays before the cover (FirstLaunchIntro).
    var intro: Bool
    /// The browsers beside Cra on the default browser step.
    var neighbours: [String]
    var isDefault: Bool
    var setDefault: Bool
    var atLogin: Bool
    /// "standard" or "strict"; none: no ad blocking (AppSettings.adBlockingChoice).
    var blocking: String?
    var pins: [Pin]
    var swatches: [[String]]
    var swatch: Int?
    var layouts: [Layout]
    var layout: String
    /// The space's own colours, for the window drawn beside the last steps.
    var palette: DesktopPalette
}

@MainActor
@Observable
final class Onboarding {
    var intro: Bool
    var isDefault = false
    var setDefault = true
    var atLogin: Bool
    var pins: [PinCandidate] = []
    var pinned: Set<String> = []
    var pinIcons: [String: Data] = [:]
    var swatch: Int?
    @ObservationIgnored private var pinsLoaded = false
    @ObservationIgnored private let shared: Shared
    let neighbours: [String]

    init(_ shared: Shared, here: Set<String>) {
        self.shared = shared
        let around = ImportSourceList.dockNeighbours(defaultBrowser: nil, installed: here, isCra: { _ in false },
                                                     fallbacks: ImportSource.allCases.filter { !$0.kind.takesExportedFile }.map(\.id))
        neighbours = [around.left, around.right].map { $0 ?? "" }
        atLogin = LoginItem.isOn
        // Less motion is the interface's to know: it says the intro is over at once.
        intro = FirstLaunchIntro.start(firstRun: true, played: shared.store.settings.introPlayed, reduceMotion: false).plays
        if intro { shared.store.settings.introPlayed = true }
        shared.tellEngine("defaultBrowser")
    }

    var offersPins: Bool { OnboardingPins.offered(favorites: shared.store.tabs(under: shared.store.focusedSpace.favoritesContainerID).count) }

    /// The ticked options, in Dia's order.
    func applySystem() {
        if setDefault && !isDefault { shared.tellEngine("defaultBrowser", n: 1) }
        if atLogin != LoginItem.isOn { LoginItem.set(atLogin) }
    }

    /// Only the browser just imported from is asked for its sites (#757).
    func loadPins(from source: ImportSource?) {
        guard !pinsLoaded else { return }
        pinsLoaded = true
        let store = shared.store
        let source = source?.kind.takesExportedFile == true ? nil : source
        let existing = Set(store.tabs(under: store.focusedSpace.favoritesContainerID).compactMap { $0.tab.flatMap { FaviconKey.key(for: $0.url) } })
        pins = OnboardingPins.presets
        guard let source else { return }
        Task { @MainActor in
            let (sites, icons) = await Task.detached(priority: .userInitiated) { () -> ([TopSite], [String: Data]) in
                let sites = source.topSites(limit: 16)
                let hosts = sites.map(\.host) + OnboardingPins.presets.map(\.host)
                return (sites, source.kind.iconStores(dataDir: source.dataDir).icons(hosts: hosts).compactMapValues { FaviconCache.png($0) })
            }.value
            let (all, ticked) = OnboardingPins.candidates(visited: sites.map { ($0.host, $0.title, $0.url) }, existing: existing)
            (pinIcons, pins, pinned) = (icons, all, ticked)
        }
    }

    func pin() {
        let picked = pins.filter { pinned.contains($0.host) }
        guard !picked.isEmpty else { return }
        var plan = ImportPlan(source: "Onboarding")
        plan.favorites = picked.map { ImportedItem(customTitle: $0.name, pageTitle: $0.name, url: $0.url, faviconPath: file(of: $0)) }
        shared.takeIcons(of: plan, archive: false)
        shared.store.apply(plan, includeArchive: false, includeSettings: false)
    }

    private func file(of pin: PinCandidate) -> String? {
        guard let icon = pinIcons[pin.host] else { return nil }
        let file = FileManager.default.temporaryDirectory.appendingPathComponent("cra-pin-\(UUID().uuidString).png")
        return (try? icon.write(to: file)).map { file.path }
    }

    func choose(swatch n: Int) {
        swatch = n
        var space = shared.store.focusedSpace
        space.theme = SpaceTheme.presets[n]
        shared.store.updateSpace(space)
    }

    func state(systemDark: Bool) -> OnboardingState {
        let settings = shared.store.settings
        return OnboardingState(intro: intro, neighbours: neighbours, isDefault: isDefault, setDefault: setDefault, atLogin: atLogin, blocking: settings.adBlockingChoice.map { $0 == .strict ? "strict" : "standard" },
                               pins: pins.map { .init(host: $0.host, name: $0.name, icon: pinIcons[$0.host].flatMap(ImportFlow.shown), on: pinned.contains($0.host)) },
                               swatches: SpaceTheme.presets.map { [$0.colors.first ?? "#808080", $0.colors.count > 1 ? $0.colors[1] : $0.colors.first ?? "#808080"] }, swatch: swatch,
                               layouts: AddressBarPlacement.allCases.map { .init(id: $0.rawValue, title: $0.title, detail: $0.detail) }, layout: settings.addressBarPlacement.rawValue,
                               palette: DesktopPalette(theme: shared.store.focusedSpace.theme, systemDark: systemDark))
    }
}

/// "Open Cra at login": DesktopLoginItem's file, or on Windows its value.
enum LoginItem {
    #if os(Linux)
    private static var file: String {
        let env = ProcessInfo.processInfo.environment
        return DesktopLoginItem.file(config: env["XDG_CONFIG_HOME"].flatMap { $0.isEmpty ? nil : $0 } ?? "\(NSHomeDirectory())/.config")
    }
    static var isOn: Bool { (try? String(contentsOfFile: file, encoding: .utf8)).map(DesktopLoginItem.starts) ?? false }
    static func set(_ on: Bool) {
        guard on else { try? FileManager.default.removeItem(atPath: file); return }
        guard let program = try? FileManager.default.destinationOfSymbolicLink(atPath: "/proc/self/exe") else { return }
        do {
            try FileManager.default.createDirectory(atPath: (file as NSString).deletingLastPathComponent, withIntermediateDirectories: true)
            try DesktopLoginItem.entry(program: program).write(toFile: file, atomically: true, encoding: .utf8)
        } catch { CraLog.note("login item: not written") }
    }
    #else
    static var isOn: Bool {
        let command = Registry.string(DesktopLoginItem.runKey, DesktopLoginItem.valueName)
        return DesktopLoginItem.starts(command: command, approved: Registry.bytes(DesktopLoginItem.approvedKey, DesktopLoginItem.valueName))
    }
    static func set(_ on: Bool) {
        // Turned off in Task Manager, it would stay off.
        Registry.remove(DesktopLoginItem.approvedKey, DesktopLoginItem.valueName)
        guard on else { return Registry.remove(DesktopLoginItem.runKey, DesktopLoginItem.valueName) }
        guard let program = WindowsModule.path(of: nil),
              Registry.set(DesktopLoginItem.runKey, DesktopLoginItem.valueName, DesktopLoginItem.command(program: program)) else {
            return CraLog.note("login item: not written")
        }
    }
    #endif
}

extension Shell {
    /// Nothing but the first launch's window takes a command while it is up; a page needs no way round it.
    var isOnboarding: Bool { importFlow?.onboarding != nil }

    func run(onboarding flow: Onboarding, _ command: ShellCommand) -> Bool? {
        let on = command.on == true
        switch command.title {
        case "introOver": flow.intro = false
        case "setDefault": flow.setDefault = on
        case "atLogin": flow.atLogin = on
        // One at a time, or neither (#2694).
        case "standard", "strict": store.settings.adBlockingChoice = on ? (command.title == "strict" ? .strict : .standard) : nil
        case "pin":
            guard let host = command.url, flow.pins.contains(where: { $0.host == host }) else { return false }
            if on { flow.pinned.insert(host) } else { flow.pinned.remove(host) }
        case "swatch":
            guard let n = command.n, SpaceTheme.presets.indices.contains(n) else { return false }
            flow.choose(swatch: n)
        case "layout":
            guard let layout = command.url.flatMap(AddressBarPlacement.init(rawValue:)) else { return false }
            store.settings.addressBarPlacement = layout
        default: return nil
        }
        return true
    }
}
