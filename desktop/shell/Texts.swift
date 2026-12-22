#if !canImport(Darwin)
import CraCore
import Foundation
#if os(Windows)
import WinSDK
#endif

/// The language Cra's own text is in: the computer's, among those `shipped-desktop.txt` lists. The files are beside this
/// library (scripts/assemble-desktop-linux.sh), as the interface's are.
enum DesktopTexts {
    static func install() {
        guard let folder = Bundle.main.resourceURL?.appendingPathComponent("l10n", isDirectory: true) else { return }
        L10n.install(L10nLaunch.catalog(folder: folder, platform: "desktop", preferred: preferred, environment: ProcessInfo.processInfo.environment,
                                        previewDefault: nil, list: L10nLaunch.desktopList))
    }

    private static var preferred: [String] {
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
