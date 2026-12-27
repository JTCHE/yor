#if !canImport(Darwin)
import CraCore
import Foundation
#if os(Windows)
import WinSDK
#endif

/// The language Cra's own text is in: the computer's, among those `shipped-desktop.txt` lists. The files are beside this
/// library (scripts/assemble-desktop-linux.sh), as the interface's are.
@MainActor enum DesktopTexts {
    static func install() {
        guard !installed else { return }
        installed = true
        var named = L10nCatalog.english
        named.brand = .yor
        L10n.install(named)
        guard let folder else { return }
        // The person's files are decoded after this, so the one value is read from settings.json here.
        let settings = try? Data(contentsOf: AppPaths.readOnlyFile("settings.json"))
        var catalog = L10nCatalog.load(language: language(chosen: L10nLaunch.chosen(settings: settings)), from: folder)
        catalog.brand = .yor
        L10n.install(catalog)
    }

    private static var installed = false
    private static var folder: URL? { Bundle.main.resourceURL?.appendingPathComponent("l10n", isDirectory: true) }

    private static func language(chosen: String?) -> String {
        folder.map { L10nLaunch.language(folder: $0, platform: "desktop", preferred: preferred, environment: ProcessInfo.processInfo.environment, previewDefault: nil, chosen: chosen, list: L10nLaunch.desktopList) } ?? "en"
    }

    /// What Settings' Language menu offers under "Same as computer".
    static var choices: [(code: String, name: String)] { L10nLanguage.choices(shipped: folder.map { L10nLaunch.shipped(in: $0, platform: "desktop", list: L10nLaunch.desktopList) } ?? []) }

    /// Whether Cra would start in another language than it runs in, with `chosen` in Settings.
    static func needsRestart(chosen: String?) -> Bool { language(chosen: chosen) != L10n.language }

    /// Chromium's locale (`DesktopLanguage.chromium`), from its `locales` folder beside this library's. The language chosen in Settings
    /// is Cra's own words' alone, as on the Mac: Chromium's locale says which language websites are asked for.
    static var chromium: String? {
        install()
        let locales = Bundle.main.resourceURL?.deletingLastPathComponent().appendingPathComponent("locales", isDirectory: true)
        return DesktopLanguage.chromium(own: language(chosen: nil), preferred: preferred, asked: ProcessInfo.processInfo.environment["CRA_L10N_LANGUAGE"],
                                        paks: locales.flatMap { try? FileManager.default.contentsOfDirectory(atPath: $0.path) } ?? [])
    }

    /// The languages the computer is set to, the most wanted first.
    static var preferred: [String] {
        #if os(Windows)
        var count: ULONG = 0, size: ULONG = 0
        guard GetUserPreferredUILanguages(DWORD(MUI_LANGUAGE_NAME), &count, nil, &size), size > 0 else { return [] }
        var names = [WCHAR](repeating: 0, count: Int(size))
        guard GetUserPreferredUILanguages(DWORD(MUI_LANGUAGE_NAME), &count, &names, &size) else { return [] }
        return DesktopLanguage.windows(names)
        #else
        return DesktopLanguage.linux(ProcessInfo.processInfo.environment)
        #endif
    }
}
#endif
