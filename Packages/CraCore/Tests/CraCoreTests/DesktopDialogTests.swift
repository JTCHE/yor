@testable import CraCore
import Foundation
import Testing

struct DesktopDialogTests {
    private func install(_ json: String) throws -> DesktopDialog? { try JSONDecoder().decode(DesktopInstallAsk.self, from: Data(json.utf8)).dialog }

    @Test func anInstallAsksInCrasSheet() throws {
        let dialog = try #require(try install(#"{"type":"install","name":"Claude","permissions":[{"line":"Read","details":["• claude.ai"]},{"line":"Notify"}],"extras":[],"icon":"AA=="}"#))
        let look = dialog.look(held: true)
        #expect(look.title == "Add the “Claude” extension to Cra?" && look.heading == "It can:" && look.message.isEmpty)
        #expect(look.lines == [.init(line: "Read", details: ["claude.ai"]), .init(line: "Notify", details: [])])
        #expect(look.icon == .extensionInstall && look.picture == "AA==" && look.spacing == [38.5, 8.5, 18, 23.5])
        #expect(dialog.holds == 0.5)
        #expect(!dialog.takes(0, input: nil, held: true) && dialog.takes(0, input: nil, held: false) && dialog.takes(1, input: nil, held: true) && !dialog.takes(2, input: nil, held: false))
        #expect(try install(#"{"type":"install","name":"Snake","permissions":[],"extras":[]}"#)?.message == ExtensionInstallDialogText.noPermissions)
    }

    /// Chromium's own dialog keeps what the sheet can't show whole.
    @Test(arguments: [
        #"{"type":"permissions","name":"A","permissions":[],"extras":[]}"#, #"{"type":"install","name":"A","permissions":[],"extras":["storeData"]}"#,
        #"{"type":"install","name":" ","permissions":[],"extras":[]}"#, #"{"type":"install","name":"A","permissions":[{"line":""}],"extras":[]}"#,
    ]) func otherPromptsStayChromiums(_ json: String) throws {
        #expect(try install(json) == nil)
    }

    @Test func quittingAsksAsOnTheMac() throws {
        #expect(DesktopDialog.quit(.none) == nil)
        let quit = try #require(DesktopDialog.quit(.confirmQuit)).look(held: false)
        #expect(quit.buttons == [.init(n: 2, title: "Quit, and don’t ask again", key: "", style: "secondary", leading: true),
                                 .init(n: 1, title: "Cancel", key: "ESC", style: "secondary", leading: false),
                                 .init(n: 0, title: "Quit", key: "↩", style: "accent", leading: false)])
        #expect(DesktopDialog.quit(.downloadsInProgress)?.look(held: false).buttons.map(\.title) == ["Keep browsing", "Close Cra"])
    }

    @Test func theOthersSayWhatTheMacsSay() {
        #expect(DesktopDialog.deleteSpace("Work").look(held: false).buttons.last == .init(n: 0, title: "Delete", key: "↩", style: "destructive", leading: false))
        #expect(DesktopDialog.removeExtension("Buoy").message == "It will be removed from this profile, with its data.")
        #expect(DesktopDialog.renameTab("Mail").input == "Mail" && DesktopDialog.renameTab("Mail").takes(0, input: "", held: false))
    }

    /// AppDelegate.offerGraphicsRelaunch: it comes by itself, so Return relaunches nothing.
    @Test(.bug("https://github.com/crabrowser/cra/issues/2637")) func slowGraphicsOfferARelaunchToAClick() {
        let look = DesktopDialog.graphics.look(held: false)
        #expect(look.title == "Graphics are running slowly." && look.message == "Relaunch Cra to fix it.")
        #expect(look.buttons == [.init(n: 1, title: "Not Now", key: "ESC", style: "secondary", leading: false), .init(n: 0, title: "Relaunch", key: "", style: "accent", leading: false)])
    }

    @Test(.bug("https://github.com/crabrowser/cra/issues/2320")) func aMoveToAnotherProfileAsksAsTheMacs() {
        let one = DesktopDialog.profileMove(ProfileMove(space: "Work", several: false)).look(held: false)
        #expect(one.title == "Move tab to Work?" && one.message.hasSuffix("your progress in this tab.\n\nThis can’t be undone!"))
        #expect(one.strong == "Work" && one.suppression == "Don’t ask again" && one.buttons.map(\.title) == ["Cancel", "Move it"])
        #expect(DesktopDialog.profileMove(ProfileMove(space: "Work", several: true)).look(held: false).buttons.last?.title == "Move them")
        #expect(DesktopDialog.lastSpace.look(held: false).strong == nil)
    }

    /// AppDialog's confirmShare and Edit Pinned URL.
    @Test func aSharedLinkAndAPinnedAddressAskAsTheMacs() {
        let share = DesktopDialog.shareLink(kind: "Folder").look(held: false)
        #expect(share.title == "Send this Folder to anyone, on any browser." && share.suppression == "Never show me this again." && share.icon == .envelope)
        #expect(share.buttons.map(\.title) == ["Cancel", "Copy Link to Folder"] && share.inset == 48.5 && share.width == 560)
        let pinned = DesktopDialog.pinnedURL("https://a.example/").look(held: false)
        #expect(pinned.title == "Edit Pinned URL" && pinned.input == "https://a.example/" && pinned.placeholder == "Enter a URL…" && pinned.suppression == nil)
    }

    @Test func theInterfaceHasDialogPalettesColours() throws {
        let file = URL(filePath: #filePath).deletingLastPathComponent().appending(path: "../../../../desktop/ui/src/dialog.json").standardizedFileURL
        if ProcessInfo.processInfo.environment["CRA_UPDATE_LOOK"] != nil { try DesktopDialog.json.write(to: file, atomically: true, encoding: .utf8) }
        #expect(try String(contentsOf: file, encoding: .utf8) == DesktopDialog.json)
        #expect(DesktopDialog.json.contains(##""card": "light-dark(#fafbff, #161c2f)""##))
    }
}
