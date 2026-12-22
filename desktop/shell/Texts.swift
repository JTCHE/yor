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
        guard let folder = Bundle.main.resourceURL?.appendingPathComponent("l10n", isDirectory: true) else { return }
        var catalog = L10nLaunch.catalog(folder: folder, platform: "desktop", preferred: preferred, environment: ProcessInfo.processInfo.environment,
                                         previewDefault: nil, list: L10nLaunch.desktopList)
        catalog.brand = .yor
        L10n.install(catalog)
    }

    private static var installed = false

    /// Chromium's locale (`DesktopLanguage.chromium`), from its `locales` folder beside this library's.
    static var chromium: String? {
        install()
        let locales = Bundle.main.resourceURL?.deletingLastPathComponent().appendingPathComponent("locales", isDirectory: true)
        return DesktopLanguage.chromium(own: L10n.language, preferred: preferred, asked: ProcessInfo.processInfo.environment["CRA_L10N_LANGUAGE"],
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
