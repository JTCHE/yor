import Foundation
import Testing
@testable import CraCore

/// Page translation on Windows and Linux: Mozilla's models on the computer.
struct DesktopTranslationTests {
    private static func model(_ from: String, _ to: String, _ size: Int = 20_000_000) -> DesktopTranslation.Model {
        .init(from: from, to: to, version: "3.0", files: ["model": .init(name: "model.\(from)\(to).bin.zst", at: "x/\(from)\(to)", size: size, sha256: "00", unpacked: size * 2)])
    }
    private let catalog = DesktopTranslation.Catalog(host: "https://models.example/", models: ["fr", "de", "ar", "zh-Hans", "nb"].flatMap { [model($0, "en"), model("en", $0)] })
    private func offer(_ language: String, _ url: String = "https://site.example/a", refuses: Bool = false, reads: [String] = ["fr-FR"], choices: DesktopTranslation.Choices = .init(), here: Bool = false) -> DesktopTranslation.Offer {
        DesktopTranslation.offer(.init(url: url, language: language, refuses: refuses), reads: reads, choices: choices, catalog: catalog) { _ in here }
    }

    @Test func languagesOfChromiumAndTheComputerAsTheModelsNameThem() {
        for (given, code) in [("en-US", "en"), ("fr_FR", "fr"), ("zh-CN", "zh-Hans"), ("zh", "zh-Hans"), ("zh-TW", "zh-Hant"), ("zh-Hant-HK", "zh-Hant"), ("no", "nb"), ("iw", "he"), ("fil", "tl"), ("pt-BR", "pt")] {
            #expect(DesktopTranslation.code(given) == code)
        }
        #expect(DesktopTranslation.code("und") == nil)
        #expect(DesktopTranslation.code("") == nil)
    }

    @Test func aRouteIsDirectOrThroughEnglish() {
        #expect(catalog.route(from: "fr", to: "en")?.map(\.id) == ["fr-en"])
        #expect(catalog.route(from: "de", to: "fr")?.map(\.id) == ["de-en", "en-fr"])
        #expect(catalog.route(from: "fr", to: "fr") == nil)
        #expect(catalog.route(from: "xx", to: "fr") == nil)
        #expect(catalog.targets == ["ar", "de", "en", "fr", "nb", "zh-Hans"])
    }

    @Test func aPageInAnotherLanguageIsOffered() {
        #expect(offer("de") == .button(to: "fr"))
        #expect(offer("en") == .button(to: "fr"))
        #expect(offer("de").button)
        // A language the person reads, or one no model knows.
        #expect(offer("en", reads: ["fr", "en"]) == .menu(to: "fr"))
        #expect(offer("fr") == .menu(to: "en"))
        #expect(offer("xx") == .none)
        #expect(offer("und") == .none)
        #expect(offer("de", "chrome://settings") == .none)
        #expect(offer("de", "file:///a.html") == .none)
        // It asks not to be; its menu still can.
        #expect(offer("de", refuses: true) == .menu(to: "fr"))
        // No model for what the person reads.
        #expect(offer("de", reads: ["xx"]) == .button(to: "en"))
    }

    @Test func choicesOfLanguagesAndSites() {
        var choices = DesktopTranslation.Choices()
        choices.never("de", true)
        #expect(offer("de", choices: choices) == .menu(to: "fr"))
        choices.always("de", true)
        #expect(choices.neverLanguages.isEmpty)
        #expect(offer("de", choices: choices, here: true) == .atOnce(to: "fr"))
        // Nothing is downloaded that nobody agreed to.
        #expect(offer("de", choices: choices) == .button(to: "fr"))
        choices.never(site: "site.example", true)
        #expect(offer("de", choices: choices, here: true) == .menu(to: "fr"))
        #expect(offer("de", "https://www.site.example/", choices: choices, here: true) == .atOnce(to: "fr"))
        choices.target = "ar"
        #expect(offer("en", "https://b.example/", choices: choices) == .button(to: "ar"))
        choices.reset()
        #expect(choices.isEmpty)
        #expect(choices.target == "ar")
    }

    @Test func choicesOfAnOlderFile() throws {
        let read = try JSONDecoder().decode(DesktopTranslation.Choices.self, from: Data(#"{"neverSites": ["a.example"], "later": 1}"#.utf8))
        #expect(read == .init(neverSites: ["a.example"]))
    }

    @Test func theMacsWords() {
        var page = DesktopTranslation.Page(url: "https://a.example", language: "de")
        var words = DesktopTranslation.words(page, target: "fr")
        #expect(words.prompt == "Translate this page to French?" && words.button == "Translate" && words.line == "Translation Available" && words.narrow == "Translate")
        page.phase = .translated(to: "fr")
        words = DesktopTranslation.words(page, target: "fr")
        #expect(words.prompt == "Translated from German." && words.button == "Use Original" && words.line == "Translated")
        #expect(DesktopTranslation.name("de", in: "fr") == "allemand")
        #expect(DesktopTranslation.name("de", title: true, in: "fr") == "Allemand")
        #expect(DesktopTranslation.name("zh-Hans") == "Chinese (Simplified)")
        #expect(DesktopTranslation.failed == "Translation error (translation)")
        #expect(DesktopTranslation.languages(but: "fr", from: "de", catalog: catalog).map(\.title) == ["Arabic", "Chinese (Simplified)", "English", "Norwegian Bokmål"])
    }

    @Test func theDownloadSaysItsSize() {
        let words = DesktopTranslation.consent(catalog.route(from: "de", to: "fr")!)
        #expect(words.title == "Download German, English, French?")
        #expect(words.detail.hasPrefix("40 MB from Mozilla, once."))
        #expect(DesktopTranslation.size(1) == "1 MB")
        #expect(DesktopTranslation.size(24_000_001) == "25 MB")
    }

    @Test func selectedText() {
        func route(_ detected: String?, page: String? = nil) -> SelectionTranslation.Route {
            DesktopTranslation.selection(detected: detected, page: page, reads: ["fr-FR"], choices: .init(), catalog: catalog)
        }
        #expect(route("de") == .translate(from: "de"))
        #expect(route("fr") == .alreadyIn("fr"))
        #expect(route(nil) == .unknownLanguage)
        #expect(route(nil, page: "de") == .translate(from: "de"))
        #expect(route("xx") == .unknownLanguage)
    }

    @Test func thePageIsLookedAtLessAndLessOften() {
        #expect([0, 4, 10, 100].map { DesktopTranslation.pause(quiet: $0) } == [0.25, 0.25, 0.5, 1])
    }

    @Test func aFramesTexts() throws {
        let taken = try JSONDecoder().decode(DesktopTranslation.Taken.self, from: Data(#"{"u":[[3,"Bonjour <b i=\"0\">toi</b>"]],"more":false,"out":1}"#.utf8))
        #expect(taken.u.map(\.id) == [3] && taken.u[0].html.contains("<b") && taken.out == 1)
    }

    /// The models Yor may download, as scripts/translation-models.py wrote them.
    @Test func theCatalogShipped() throws {
        let file = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("../../../../resources/translation/models.json").standardized
        let shipped = try JSONDecoder().decode(DesktopTranslation.Catalog.self, from: Data(contentsOf: file))
        #expect(shipped.host.hasPrefix("https://") && shipped.host.hasSuffix("/"))
        #expect(shipped.models.count > 100 && Set(shipped.models.map(\.id)).count == shipped.models.count)
        for model in shipped.models {
            #expect(model.isSafe && model.size > 1_000_000 && model.size < 100_000_000)
            #expect(model.files.values.allSatisfy { $0.sha256.count == 64 && $0.name.hasSuffix(".zst") && $0.unpacked >= $0.size / 2 })
            #expect(DesktopTranslation.code(model.from) == model.from && DesktopTranslation.code(model.to) == model.to)
        }
        #expect(shipped.route(from: "de", to: "fr")?.count == 2)
        #expect(DesktopTranslation.File(name: "../a", at: "", size: 1, sha256: "", unpacked: 1).isSafe == false)
    }

    @Test func settingsListEachLanguageOnce() {
        let settings = DesktopTranslation.Settings(installed: [Self.model("de", "en"), Self.model("en", "de"), Self.model("en", "fr")], choices: .init(alwaysLanguages: ["de"], neverSites: ["a.example"]), catalog: catalog)
        #expect(settings.installed == [.init(id: "fr", title: "French", detail: "20 MB"), .init(id: "de", title: "German", detail: "40 MB")])
        #expect(settings.always.map(\.title) == ["German"] && settings.sites.map(\.id) == ["a.example"] && settings.languages.count == 6)
    }

    @Test func theBarHasTheButtonRightBeforeTheSiteControls() {
        func bar(_ translate: Bool?) -> [DesktopPaneBar.Item] { DesktopPaneBar(empty: false, inSplit: false, sidebarVisible: true, focused: true, translate: translate).right }
        #expect(!bar(nil).contains { $0.kind == "translate" })
        #expect(bar(false).prefix(2).map(\.kind) == ["translate", "sites"] && bar(false).first?.on == nil)
        #expect(bar(true).first?.on == true)
    }

    @Test func settingsHaveItInPrivacyAndTheResetInAbout() {
        #expect(DesktopSettings.sections(.privacy, AppSettings()).contains { $0.rows.map(\.id) == ["translation"] })
        #expect(DesktopSettings.sections(.about, AppSettings()).compactMap(\.buttons).map { $0.map(\.value) } == [["moreSettings", "resetTranslation"]])
    }
}
