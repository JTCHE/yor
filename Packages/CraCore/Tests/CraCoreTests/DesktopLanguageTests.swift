@testable import CraCore
import Foundation
import Testing

@Suite struct DesktopLanguageTests {
    @Test func linuxReadsItsLanguagesAsGettextDoes() {
        #expect(DesktopLanguage.linux(["LANG": "fr_FR.UTF-8"]) == ["fr-FR"])
        #expect(DesktopLanguage.linux(["LANG": "de_DE@euro", "LC_MESSAGES": "fr_CA.UTF-8"]) == ["fr-CA"])
        #expect(DesktopLanguage.linux(["LANG": "de_DE.UTF-8", "LC_MESSAGES": "fr_FR", "LC_ALL": "it_IT.UTF-8"]) == ["it-IT"])
        #expect(DesktopLanguage.linux(["LANG": "en_US.UTF-8", "LANGUAGE": "fr_CA:fr:en_US"]) == ["fr-CA", "fr", "en-US"])
        #expect(DesktopLanguage.linux(["LANG": "fr_FR.UTF-8", "LC_ALL": ""]) == ["fr-FR"], "an empty one says nothing")
        #expect(DesktopLanguage.linux(["LANG": "fr_FR.UTF-8", "LC_ALL": "C.UTF-8", "LANGUAGE": "fr"]) == [], "plain English asked for")
        #expect(DesktopLanguage.linux([:]) == [])
    }

    @Test func windowsNamesEndWithAZeroEach() {
        #expect(DesktopLanguage.windows(Array("fr-FR\0en-US\0\0".utf16)) == ["fr-FR", "en-US"])
        #expect(DesktopLanguage.windows(Array("fr-FR\0en-US\0\0junk\0".utf16)) == ["fr-FR", "en-US"])
        #expect(DesktopLanguage.windows([0, 0]) == [] && DesktopLanguage.windows([]) == [])
    }

    @Test func theDesktopShipsItsOwnLanguages() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("DesktopLanguage-\(UUID())")
        defer { try? FileManager.default.removeItem(at: folder) }
        for language in ["fr", "ru"] {
            let own = folder.appendingPathComponent("\(language).lproj")
            try FileManager.default.createDirectory(at: own, withIntermediateDirectories: true)
            try Data(#""Close Tab" = "\#(language)";"#.utf8).write(to: own.appendingPathComponent("Localizable.strings"))
        }
        try Data("ru\n".utf8).write(to: folder.appendingPathComponent("shipped.txt"))
        try Data("fr\n".utf8).write(to: folder.appendingPathComponent(L10nLaunch.desktopList))
        func language(_ preferred: String, _ list: String, _ environment: [String: String] = [:]) -> String {
            L10nLaunch.catalog(folder: folder, platform: "desktop", preferred: [preferred], environment: environment, previewDefault: nil, list: list).language
        }
        #expect(language("fr-FR", L10nLaunch.desktopList) == "fr" && language("ru-RU", L10nLaunch.desktopList) == "en")
        #expect(language("ru-RU", "shipped.txt") == "ru" && language("fr-FR", "shipped.txt") == "en")
        #expect(language("de-DE", L10nLaunch.desktopList, ["CRA_L10N_LANGUAGE": "ru"]) == "ru", "one that isn't shipped, for its translator")
    }

    @Test func countedFormsFollowEachLanguage() {
        func forms(_ language: String, _ counts: [Int]) -> [String] { counts.map { L10nPluralForms.category($0, language: language) } }
        #expect(forms("en", [0, 1, 2, 21]) == ["other", "one", "other", "other"])
        #expect(forms("fr", [0, 1, 2, 1_000_000]) == ["one", "one", "other", "many"])
        #expect(forms("fr-CA", [0]) == ["one"])
        #expect(forms("pt-BR", [0, 1, 2]) == ["one", "one", "other"] && forms("pt-PT", [0, 1]) == ["other", "one"])
        #expect(forms("ru", [0, 1, 2, 5, 11, 12, 21, 22, 111]) == ["many", "one", "few", "many", "many", "many", "one", "few", "many"])
        #expect(forms("pl", [1, 2, 5, 12, 21, 22]) == ["one", "few", "many", "many", "many", "few"])
        #expect(forms("cs", [1, 3, 5]) == ["one", "few", "other"])
        #expect(forms("ar", [0, 1, 2, 3, 11, 100]) == ["zero", "one", "two", "few", "many", "other"])
        #expect(forms("zh-Hans", [1, 5]) == ["other", "other"] && forms("ja", [1]) == ["other"])
        #expect(forms("ro", [0, 1, 19, 20, 101]) == ["few", "one", "few", "other", "few"])
        #expect(forms("lt", [1, 2, 11, 10]) == ["one", "few", "other", "other"] && forms("lv", [0, 1, 11, 2]) == ["zero", "one", "zero", "other"])
    }

    @Test func theFormsAreReadFromTheFile() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("PluralForms-\(UUID()).lproj")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        func entry(_ format: String, _ forms: [String: String]) -> [String: Any] {
            ["NSStringLocalizedFormatKey": format, "n": ["NSStringFormatSpecTypeKey": "NSStringPluralRuleType", "NSStringFormatValueTypeKey": "lld"].merging(forms) { $1 }]
        }
        let plist: [String: Any] = [
            "%lld tabs": entry("%#@n@", ["one": "%lld onglet", "other": "%lld onglets"]),
            "Close %lld tabs": entry("Fermer %#@n@ ?", ["zero": "rien", "one": "%lld onglet", "other": "%lld onglets"]),
            "%lld windows": entry("%#@n@", ["one": "%@ fenêtre", "other": "%@ fenêtres"]),
        ]
        try PropertyListSerialization.data(fromPropertyList: plist, format: .xml, options: 0).write(to: folder.appendingPathComponent("Localizable.stringsdict"))
        let forms = L10nPluralForms(folder: folder)
        #expect(forms.format("%lld tabs", count: 1, language: "fr") == "%lld onglet" && forms.format("%lld tabs", count: 2, language: "fr") == "%lld onglets")
        #expect(forms.format("Close %lld tabs", count: 0, language: "fr") == "Fermer rien ?" && forms.format("Close %lld tabs", count: 3, language: "fr") == "Fermer %lld onglets ?")
        #expect(forms.format("%lld windows", count: 2, language: "fr") == nil, "it reads a value Cra doesn't pass")
        #expect(forms.flat["%lld tabs|one"] == "%lld onglet" && forms.flat["Close %lld tabs|other"] == "Fermer %lld onglets ?" && forms.flat.count == 5, "for the interface")
        #expect(forms.format("%lld spaces", count: 2, language: "fr") == nil)
        #expect(L10nPluralForms(folder: folder.appendingPathComponent("none")).entries.isEmpty)
    }

    @Test func aDownloadsLineIsInTheLanguage() {
        #expect(DesktopLanguage.line("4.7/24.0 MB · 12s", in: .english) == "4.7/24.0 MB · 12s" && DesktopLanguage.origin("PDF from example.com") == "PDF from example.com")
        let french = L10nCatalog(language: "fr", strings: ["MB": "Mo", "KB": "Ko"])
        #expect(DesktopLanguage.line("4.7/24.0 MB · 12s", in: french) == "4,7/24,0\u{a0}Mo · 12s")
        #expect(DesktopLanguage.line("9.7 MB/s", in: french) == "9,7\u{a0}Mo/s" && DesktopLanguage.line("12 KB", in: french) == "12\u{a0}Ko")
        #expect(DesktopLanguage.line("Annulé · 1.2.example.com", in: french) == "Annulé · 1.2.example.com", "an address keeps its points")
    }

    @Test func theMacsWordsNameAComputerInTheLanguageToo() {
        let french = L10nCatalog(language: "fr", strings: ["this Mac": "ce Mac", "this computer": "cet ordinateur", "your other Mac": "votre autre Mac",
                                                           "your other computer": "votre autre ordinateur", "computer": "ordinateur"])
        #expect(DesktopWords.onThisComputer("Rien n’est enregistré sur ce Mac.", in: french) == "Rien n’est enregistré sur cet ordinateur.")
        #expect(DesktopWords.onThisComputer("Nothing on this Mac.", in: french) == "Nothing on this computer.")
        #expect(DesktopSync.words("Votre autre Mac a écrit après ce Mac.", in: french) == "Votre autre ordinateur a écrit après cet ordinateur.")
        #expect(DesktopSync.words("Your other Mac wrote after this one.", in: .english) == "Your other computer wrote after this one.")
    }

    /// Text put together from parts reads as French once each has its translation.
    @Test func theFrenchFitsTogether() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let french = L10nCatalog.load(language: "fr", from: root.appendingPathComponent("resources/l10n"))
        #expect(french.language == "fr" && french.lookup("New Tab") == "Nouvel onglet")
        #expect(french.plural("%lld tabs", one: "%lld tab", 0) == "0 onglet" && french.plural("%lld tabs", one: "%lld tab", 2) == "2 onglets")
        #expect(DesktopWords.onThisComputer(french.lookup("Couldn’t save the network filters on this Mac."), in: french) == "Impossible d’enregistrer les filtres réseau sur cet ordinateur.")
        let site = "meet.example", wants = french.text("access your \(french.lookup("camera") + ", " + french.lookup("microphone"))")
        #expect(french.text("Allow \(site) to \(wants)?") == "Autoriser meet.example à accéder à votre caméra, micro\u{a0}?")
        let name = "Chrome"
        let keychain = DesktopWords.onThisComputer(french.text("macOS did not unlock \(name)'s data."), in: french)
        #expect(keychain == "Votre trousseau n’a pas déverrouillé les données de Chrome.", "the system's words are found in the sentence")
        // Formats of dates quote their words, and the notice of a hidden pointer has its key replaced.
        for text in french.texts.values where !text.contains("HH:mm") && !text.contains("'esc'") {
            #expect(!text.contains("'") && !text.contains(" ?") && !text.contains(" !") && !text.contains(" :") && !text.contains(" ;") && !text.contains("« ") && !text.contains(" »"), "\(text)")
        }
    }

    @Test func chromiumSpeaksCrasLanguage() {
        let paks = ["en-US", "en-GB", "fr", "fr_FEMININE", "de", "tr", "pt-BR", "pt-PT", "zh-CN", "zh-TW"].map { "\($0).pak" } + ["fr.pak.info"]
        func locale(_ own: String, _ preferred: [String], asked: String? = nil) -> String? {
            DesktopLanguage.chromium(own: own, preferred: preferred, asked: asked, paks: paks)
        }
        #expect(locale("fr", ["fr-FR"]) == "fr" && locale("fr", ["fr-CA", "en-US"]) == "fr")
        #expect(locale("fr", ["tr-TR", "fr-FR"]) == "fr", "Turkish isn't shipped: both are in French")
        #expect(locale("en", ["en-GB", "fr-FR"]) == "en-GB" && locale("en", ["en-US"]) == "en-US")
        #expect(locale("en", ["de-DE"]) == "de", "Cra has no German: Chromium keeps the computer's, as on the Mac")
        #expect(locale("en", []) == "en-US", "LC_ALL=C")
        #expect(locale("fr", ["en-US"], asked: "fr") == "fr" && locale("en", ["fr-FR"], asked: "en") == "en-US")
        #expect(locale("en", ["fr-FR"], asked: "xx") == "fr", "one Cra doesn't have says nothing")
        #expect(DesktopLanguage.chromium(own: "fr", preferred: ["fr"], asked: nil, paks: []) == nil, "no locales beside it")
    }

    @Test func aLabelInTheMiddleOfAFrenchSentenceIsSmall() {
        #expect(L10nLanguage.inline("Dossier", in: "fr") == "dossier" && L10nLanguage.inline("Écran partagé", in: "fr") == "écran partagé")
        #expect(L10nLanguage.inline("PDF", in: "fr") == "PDF", "not an abbreviation")
        #expect(L10nLanguage.inline("Folder", in: "en") == "Folder" && L10nLanguage.inline("Klasör", in: "tr") == "Klasör" && L10nLanguage.inline("", in: "fr") == "")
        #expect(TabGroupEdits.createFolderHelp(cards: false) == "Create Folder" && TabGroupEdits.createFolderHelp(cards: true) == "Create Group")
    }

    @Test func aSignInNamesItsOrganization() {
        #expect(DesktopLiveFolder.organization(signingInBy: "Sign In to acme with SSO…") == "acme")
        #expect(DesktopLiveFolder.organization(signingInBy: "Sign In to GitHub…") == nil && DesktopLiveFolder.organization(signingInBy: "Sign In to  with SSO…") == nil)
        #expect(DesktopLiveFolder.action("Sign In to acme with SSO…") == "Sign In to acme with SSO…")
    }

    @Test func textOnlyTheDesktopAsksForIsEnglishWithoutATranslation() {
        let n = 3
        #expect(L10n.desktop("\(n) lists") == "3 lists" && L10n.desktopKey("clear") == "clear")
        #expect(PermissionPrompt.question(origin: "https://meet.example", kinds: 1 | 2) == "Allow meet.example to access your camera, microphone?")
        #expect(PermissionPrompt.message(origin: "https://meet.example", kinds: 1 | 2 | 4) == "https://meet.example wants to use your camera, microphone and location")
        #expect(SiteMoreMenu.Row.allCases.map(\.title) == SiteMoreMenu.Row.allCases.map(\.rawValue))
    }
}
