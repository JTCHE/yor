import CraCore
import Foundation
import Testing

/// Windows' and Linux's app is Yor; the files it shares with the Mac's say Cra.
struct DesktopBrandTests {
    private let yor = DesktopBrand.yor

    @Test func theAppIsYorWhereverItsTextNamesIt() {
        #expect(yor.words("Quit Cra?") == "Quit Yor?")
        #expect(yor.words("Press it twice to use Cra’s shortcut. Cra's own, in Cra.") == "Press it twice to use Yor’s shortcut. Yor's own, in Yor.")
        #expect(yor.words("Ctrl+Q demande d’abord « Quitter Cra ? ».") == "Ctrl+Q demande d’abord « Quitter Yor ? ».")
        #expect(yor.words("Share Cra\nwith a friend") == "Share Yor\nwith a friend")
        #expect(yor.words("Craft, CraCore and Crane") == "Craft, CraCore and Crane")
        #expect(yor.words("The same list is at chrome://settings/handlers.") == "The same list is at yor://settings/handlers.")
        #expect(yor.words("Nothing here") == "Nothing here")
    }

    /// What is really Cra's, the Mac's browser, keeps its name: the credits, the Mac's app, and the folder both write.
    @Test func theMacsBrowserKeepsItsName() {
        for kept in ["Based on Cra by Victor Kildahl", "Basé sur Cra de Victor Kildahl", "Sync with Cra for Mac", "la synchronisation avec Cra pour Mac",
                     "Choose where to save a “Cra” folder", "un dossier « Cra » avec", "un dossier «\u{A0}Cra\u{A0}»", "Exported to %@/Cra."] {
            #expect(yor.words(kept) == kept)
        }
        #expect(yor.words("Yor is based on Cra by Victor. Open Cra.") == "Yor is based on Cra by Victor. Open Yor.")
    }

    /// Only the app's own words: a page's title goes in after.
    @Test func whatATextIsFilledWithStays() {
        var french = L10nCatalog(language: "fr", strings: ["Hide “%@” from Cra": "Masquer « %@ » de Cra", "Open state of Cra": "Cra ouvert"])
        french.brand = yor
        #expect(french.text("Hide “\("Cra for beginners")” from Cra") == "Masquer « Cra for beginners » de Yor")
        #expect(french.text("Close Cra and \("Cra")") == "Close Yor and Cra")
        #expect(french.lookup("Quit Cra") == "Quit Yor")
        #expect(french.lookup("Open state of Cra", english: "Cra open") == "Yor ouvert")
        #expect(french.lookup("Other", english: "Cra open") == "Yor open")
        #expect(french.plural("%lld tabs in Cra", one: "%lld tab in Cra", 1) == "1 tab in Yor")
        #expect(L10nCatalog.english.text("Quit Cra") == "Quit Cra")
    }

    @Test func itsAddressesAreYors() {
        #expect(ChromePageAddress.display("chrome://settings/searchEngines", as: "yor://") == "yor://settings/searchEngines")
        #expect(ChromePageAddress.typed("yor://settings", as: "yor://") == "chrome://settings")
        #expect(ChromePageAddress.typed("YOR://flags/#smooth-scrolling", as: "yor://") == "chrome://flags/#smooth-scrolling")
        // As the alphas wrote them, and Arc.
        #expect(ChromePageAddress.typed("cra://history", as: "yor://") == "chrome://history")
        #expect(ChromePageAddress.typed("arc://history", as: "yor://") == "chrome://history")
        #expect(ChromePageAddress.query("chrome://sett", as: "yor://") == "yor://sett" && ChromePageAddress.query("cra://sett", as: "yor://") == "yor://sett")
        #expect(ChromePageAddress.query("yor://sett", as: "yor://") == "yor://sett")
    }
}
