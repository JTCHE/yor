import Foundation
import Testing
@testable import CraCore

@Suite struct DesktopOnboardingTests {
    @Test func offersTheVisitedSitesThenTheKnownOnes() {
        let visited = [("news.example", "News | Today", "https://news.example/"), ("github.com", "GitHub: where the world builds software", "https://github.com/"),
                       ("kept.example", "Kept", "https://kept.example/"), ("shop.long.example", "A title much too long to be a name", "https://shop.long.example/"),
                       ("news.example", "Again", "https://news.example/"), ("b.example", "", "https://b.example/"), ("c.example", "C", "https://c.example/"),
                       ("d.example", "D", "https://d.example/"), ("e.example", "E", "https://e.example/")].map { (host: $0.0, title: $0.1, url: $0.2) }
        let (all, ticked) = OnboardingPins.candidates(visited: visited, existing: ["kept.example"])
        #expect(all.count == 12)
        #expect(all.prefix(6).map(\.name) == ["News", "GitHub", "Long", "B", "C", "D"])
        #expect(ticked == ["news.example", "github.com", "shop.long.example", "b.example"])
        #expect(all.filter { $0.host == "github.com" }.count == 1)
        #expect(all[6].name == "Gmail")
    }

    @Test func withoutAnImportOnlyTheKnownOnes() {
        let (all, ticked) = OnboardingPins.candidates(visited: [], existing: [])
        #expect(all == OnboardingPins.presets && ticked.isEmpty)
        #expect(OnboardingPins.offered(favorites: 3) && !OnboardingPins.offered(favorites: 4))
    }

    @Test func opensAtLoginOnWindows() {
        let command = DesktopLoginItem.command(program: #"C:\Program Files\Yor\yor.exe"#)
        #expect(command == #""C:\Program Files\Yor\yor.exe""#)
        #expect(DesktopLoginItem.starts(command: command, approved: nil))
        // Task Manager: 2 is on, 3 is off, each with the time after it.
        #expect(DesktopLoginItem.starts(command: command, approved: [2, 0, 0, 0]))
        #expect(!DesktopLoginItem.starts(command: command, approved: [3, 0, 0, 0, 7]))
        #expect(!DesktopLoginItem.starts(command: nil, approved: nil))
        #expect(!DesktopLoginItem.starts(command: "", approved: [2]))
    }

    @Test func opensAtLogin() {
        #expect(DesktopLoginItem.file(config: "/home/ada/.config") == "/home/ada/.config/autostart/yor.desktop")
        let entry = DesktopLoginItem.entry(program: "/home/ada/my $apps/100%/yor-browser")
        #expect(entry.contains(#"Exec="/home/ada/my \\$apps/100%%/yor-browser""#))
        #expect(DesktopLoginItem.starts(entry))
        #expect(!DesktopLoginItem.starts(entry + "Hidden=true\n"))
        #expect(!DesktopLoginItem.starts(entry.replacingOccurrences(of: "enabled=true", with: "enabled=false")))
    }

    @Test func crasOwnEntryBecomesYorsAsItWas() {
        let old = DesktopLoginItem.entry(program: "/opt/cra/cra-browser").replacingOccurrences(of: "Name=Yor", with: "Name=Cra").replacingOccurrences(of: "Icon=yor", with: "Icon=cra")
        #expect(DesktopLoginItem.renamed(old, program: "/opt/yor/yor-browser") == DesktopLoginItem.entry(program: "/opt/yor/yor-browser"))
        let off = DesktopLoginItem.renamed(old + "Hidden=true\n", program: "/opt/yor/yor-browser")
        #expect(off.map(DesktopLoginItem.starts) == false)
        #expect(DesktopLoginItem.renamed("[Desktop Entry]\nName=Other\nExec=x\n", program: "/opt/yor/yor-browser") == nil)
    }

    @Test func theInterfacePlaysCraCoresIntro() throws {
        let root = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let file = root.appending(path: "desktop/ui/test/intro-samples.json")
        if ProcessInfo.processInfo.environment["CRA_UPDATE_LOOK"] != nil { try DesktopIntro.samples.write(to: file, atomically: true, encoding: .utf8) }
        #expect(try String(contentsOf: file, encoding: .utf8) == DesktopIntro.samples)
    }
}
