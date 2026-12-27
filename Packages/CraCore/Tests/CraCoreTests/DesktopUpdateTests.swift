@testable import CraCore
import Foundation
import Testing

@Suite struct DesktopUpdateTests {
    private func v(_ text: String) -> DesktopVersion { DesktopVersion(text)! }
    private let now = Date(timeIntervalSince1970: 1_780_000_000)

    @Test func versionsAreInOrder() {
        let all = ["0.1.0-alpha.2", "0.1.0-alpha.10", "0.1.0-beta.1", "0.1.0-rc.1", "0.1.0", "0.1.1-alpha.1", "0.1.1", "0.2.0", "0.10.0", "1.0.0"]
        #expect(all.reversed().map(v).sorted().map(\.description) == all)
        #expect(!(v("0.1.0") < v("0.1.0")))
        for bad in ["", "1.0", "v1.0.0", "1.0.0-", "1.0.0-alpha", "1.0.0-alpha.1.2", "01.0.0", "1.0.0-alpha.02", "1.0.0/../x", "1.0.0\n", "9999999999999999999.0.0"] {
            #expect(DesktopVersion(bad) == nil, "\(bad)")
        }
    }

    private func list(_ releases: [(String, Bool, Bool)]) -> Data {
        try! JSONSerialization.data(withJSONObject: releases.map { ["tag_name": $0.0, "draft": $0.1, "prerelease": $0.2, "body": "An alpha.\n\n- **One** thing\n- `Another`\n"] as [String: Any] })
    }

    @Test func theHighestReleaseAboveThisOne() throws {
        let all = list([("v9.0.0", false, false), ("desktop-v0.1.0-alpha.3", false, true), ("desktop-v0.1.0-alpha.10", false, true), ("desktop-v0.1.0-alpha.11", true, true),
                        ("desktop-v0.1.0-alpha.2", false, true), ("desktop-vnext", false, true)])
        let found = try DesktopUpdate.newest(in: all, above: v("0.1.0-alpha.2"))
        #expect(found == .init(version: v("0.1.0-alpha.10"), notes: ["One thing", "Another"]))
        #expect(try DesktopUpdate.newest(in: all, above: v("0.1.0-alpha.10")) == nil)
        #expect(throws: (any Error).self) { try DesktopUpdate.newest(in: Data(#"{"message":"API rate limit exceeded"}"#.utf8), above: v("0.1.0")) }
    }

    @Test func aReleaseIsNotOfferedAnAlpha() throws {
        let all = list([("desktop-v0.2.0-alpha.1", false, true), ("desktop-v0.1.2", false, true), ("desktop-v0.1.1", false, false)])
        #expect(try DesktopUpdate.newest(in: all, above: v("0.1.0"))?.version == v("0.1.1"))
        #expect(try DesktopUpdate.newest(in: all, above: v("0.1.0-alpha.9"))?.version == v("0.2.0-alpha.1"))
    }

    @Test func addressesAreMadeHere() {
        let source = DesktopUpdate.Source.gitHub
        #expect(source.list == "https://api.github.com/repos/JTCHE/yor/releases?per_page=30")
        #expect(source.file("SHA256SUMS", of: v("0.1.0-alpha.3"))?.absoluteString == "https://github.com/JTCHE/yor/releases/download/desktop-v0.1.0-alpha.3/SHA256SUMS")
        #expect(source.page(v("0.1.0")) == "https://github.com/JTCHE/yor/releases/tag/desktop-v0.1.0")
        #expect(DesktopUpdate.Source(test: "https://localhost:8099/updates") != nil)
        for other in ["https://example.com", "http://localhost:1", "https://localhost.example.com", "https://localhost@example.com", ""] { #expect(DesktopUpdate.Source(test: other) == nil, "\(other)") }
    }

    @Test func howItWasInstalled() {
        func found(windows: Bool = false, appImage: Bool = false, marked: Bool = true, uninstaller: Bool = false, script: Bool = false, writable: Bool = true, keyed: Bool = true) -> DesktopUpdate.Install {
            .found(windows: windows, appImage: appImage, marked: marked, uninstaller: uninstaller, script: script, writable: writable, keyed: keyed)
        }
        #expect(found(windows: true, uninstaller: true) == .setup)
        #expect(found(windows: true) == .package) // the zip, unpacked
        #expect(found(appImage: true) == .appImage)
        #expect(found(script: true) == .folder)
        #expect(found() == .package) // /opt/cra
        #expect(found(script: true, writable: false) == .package)
        #expect(found(marked: false, script: true) == .package)
        // Nothing to check a signature with: nothing is ever installed.
        #expect(found(appImage: true, keyed: false) == .package)
    }

    @Test func ourPackagesAreInstalledByTheirManager() {
        func found(_ manager: DesktopUpdate.Install?, windows: Bool = false, appImage: Bool = false, marked: Bool = true, script: Bool = false, keyed: Bool = true) -> DesktopUpdate.Install {
            .found(windows: windows, appImage: appImage, marked: marked, uninstaller: false, script: script, writable: false, keyed: keyed, manager: manager)
        }
        for manager in [DesktopUpdate.Install.deb, .rpm, .arch] { #expect(found(manager) == manager && manager.isPackage) }
        #expect(found(nil) == .package && found(.deb, marked: false) == .package && found(.deb, script: true) == .package && found(.deb, appImage: true) == .package && found(.deb, keyed: false) == .package)
        // The releases' own names (desktop-v0.1.0-alpha.4).
        #expect([DesktopUpdate.Install.deb, .rpm, .arch].map { $0.file(v("0.1.0-alpha.4")) } == ["yor-browser_0.1.0-alpha.4_amd64.deb", "yor-browser-0.1.0-alpha.4-1.x86_64.rpm", "yor-browser-0.1.0alpha.4-1-x86_64.pkg.tar.zst"])
        // Never by itself, and the window says that a password is asked.
        #expect(!DesktopUpdate.Record().downloads(v("0.1.0"), install: .deb))
        let release = DesktopUpdate.Release(version: v("0.1.1"), notes: [])
        #expect(DesktopUpdate.window(.found(release), version: v("0.1.0"), install: .rpm).button?.action == .download)
        #expect(DesktopUpdate.window(.ready(release), version: v("0.1.0"), install: .arch).status.contains("password"))
    }

    /// Installed from packages.yorbrowser.com or the AUR, apt, dnf or the AUR's own tools bring the next version: Yor only says that it is out.
    @Test func aPackageOfARepositoryIsLeftToIt() {
        func manager(dpkg: Bool = false, pacman: [String] = [], rpm: Bool = false, _ files: String...) -> DesktopUpdate.Install? {
            DesktopUpdate.manager(dpkg: dpkg, pacman: pacman, rpm: rpm, repositories: files)
        }
        let source = "Types: deb\nURIs: https://packages.yorbrowser.com/apt\nSuites: stable\nComponents: main\nSigned-By:\n -----BEGIN PGP PUBLIC KEY BLOCK-----\n .\n mDMEZ\n"
        #expect(manager(dpkg: true) == .deb)
        #expect(manager(dpkg: true, source) == nil)
        #expect(manager(dpkg: true, "Types: deb\nURIs: https://deb.debian.org/debian\nSuites: trixie\n", source) == nil)
        #expect(manager(dpkg: true, "deb [signed-by=/etc/apt/keyrings/yor.asc] https://packages.yorbrowser.com/apt stable main\n") == nil)
        // Switched off, written about, or another's.
        #expect(manager(dpkg: true, "Enabled: no\n" + source) == .deb)
        #expect(manager(dpkg: true, "Enabled: no\n" + source + "\n" + source) == nil)
        #expect(manager(dpkg: true, "# deb https://packages.yorbrowser.com/apt stable main\n") == .deb)
        #expect(manager(dpkg: true, "deb https://example.com/packages.yorbrowser.com/apt stable main\n", "deb https://packages.yorbrowser.com.example.com/apt stable main\n") == .deb)

        let repo = "[yor]\nname=Yor\nbaseurl=https://packages.yorbrowser.com/rpm\nenabled=1\n"
        #expect(manager(rpm: true) == .rpm)
        #expect(manager(rpm: true, "[fedora]\nmetalink=https://mirrors.fedoraproject.org/x\n", repo) == nil)
        #expect(manager(rpm: true, repo.replacingOccurrences(of: "enabled=1\n", with: "")) == nil)
        #expect(manager(rpm: true, repo.replacingOccurrences(of: "enabled=1", with: "enabled = 0")) == .rpm)
        // What `dnf config-manager setopt yor.enabled=0` writes, in a file of its own.
        #expect(manager(rpm: true, repo, "[yor]\nenabled=0\n") == .rpm)
        #expect(manager(rpm: true, repo, "[other]\nenabled=0\n") == nil)

        #expect(manager(pacman: ["yay-12.0-1", "yor-browser-0.1.0beta.3-1"]) == .arch)
        #expect(manager(pacman: ["yor-browser-bin-0.1.0beta.3-1"]) == nil && manager(pacman: ["yor-1.0-1"]) == nil)
        #expect(manager() == nil)
    }

    // MARK: Signatures. The Ed25519 itself is tested where it is (desktop/tests/signature_test.c); here, who is asked and when.

    private let key = Data(repeating: 7, count: 32), signature = Data(repeating: 1, count: 64), sum = String(repeating: "a", count: 64)
    private func sums(_ names: [String]) -> Data { Data(names.map { "\(sum)  \($0)\n" }.joined().utf8) }
    private func expected(_ sums: Data, _ signature: Data?, _ install: DesktopUpdate.Install = .folder, good: Bool = true) -> Result<String, DesktopUpdate.Refusal> {
        DesktopUpdate.expected(sums: sums, signature: signature, key: key, version: v("0.1.0-alpha.3"), install: install) { s, m, k in good && s == self.signature && m == sums && k == self.key }
    }
    private let whole = ["Yor-0.1.0-alpha.3-x86_64.AppImage", "Yor-Setup-0.1.0-alpha.3.exe", "yor-linux-x64.tar.zst"]

    @Test func aSignedFileIsTaken() {
        for install in [DesktopUpdate.Install.setup, .appImage, .folder] { #expect(expected(sums(whole), signature, install) == .success(sum)) }
        #expect(expected(Data("\(sum) *Yor-Setup-0.1.0-alpha.3.exe\n".utf8), signature, .setup) == .success(sum))
    }

    @Test func anUnsignedOrWronglySignedOneIsRefused() {
        #expect(expected(sums(whole), nil) == .failure(.unsigned))
        #expect(expected(sums(whole), Data()) == .failure(.unsigned))
        #expect(expected(sums(whole), signature.dropLast()) == .failure(.badSignature))
        #expect(expected(sums(whole), signature, good: false) == .failure(.badSignature))
    }

    @Test func anOldSignedListDoesNotPassForANewOne() {
        #expect(expected(sums(["Yor-0.1.0-alpha.2-x86_64.AppImage", "Yor-Setup-0.1.0-alpha.2.exe", "yor-linux-x64.tar.zst"]), signature) == .failure(.otherVersion))
        #expect(expected(sums(["Yor-Setup-0.1.0-alpha.3.exe"]), signature) == .failure(.noFile))
        #expect(expected(sums(whole + ["yor-linux-x64.tar.zst"]), signature) == .failure(.damaged)) // twice
        #expect(expected(sums(whole), signature, .package) == .failure(.noFile))
    }

    @Test func aKeyIs32Bytes() {
        #expect(DesktopUpdate.key(key.base64EncodedString()) == key)
        for bad in ["", "AAAA", Data(count: 32).base64EncodedString(), "not base64"] { #expect(DesktopUpdate.key(bad) == nil) }
    }

    // MARK: Restarting by itself, and going on

    /// SoftwareUpdater.considerAutoRestart's.
    @Test func thePersonIsAway() {
        #expect(DesktopUpdate.isAway(background: 600, idle: 120) && DesktopUpdate.isAway(background: 0, idle: 1800))
        #expect(!DesktopUpdate.isAway(background: 600, idle: 119) && !DesktopUpdate.isAway(background: 599, idle: 1799))
        #expect(DesktopUpdate.isAway(background: 3, idle: 3, quick: 3) && !DesktopUpdate.isAway(background: 0, idle: 2, quick: 3))
        var record = DesktopUpdate.Record()
        _ = record.starts(v("0.1.0"))
        (record.installing, record.restarts, record.away) = (v("0.1.1"), true, true)
        let start = record.starts(v("0.1.1"))
        #expect(start.restarted && start.away && !record.away)
        #expect(!record.starts(v("0.1.1")).away)
    }

    @Test func aBrokenDownloadGoesOnFromWhereItWas() {
        #expect(DesktopUpdate.resume(status: 206, contentRange: "bytes 100-199/200", had: 100) == .append(total: 200))
        // Not what was asked for: what is there would be wrong.
        for (range, had) in [("bytes 0-199/200", 100), ("bytes 100-199/*", 100), ("bytes 200-199/200", 200), (nil, 100)] as [(String?, Int64)] {
            #expect(DesktopUpdate.resume(status: 206, contentRange: range, had: had) == .fail)
        }
        #expect(DesktopUpdate.resume(status: 200, contentRange: nil, had: 100) == .restart)
        for status in [404, 416, 500, 0] { #expect(DesktopUpdate.resume(status: status, contentRange: nil, had: 100) == .fail) }
    }

    // MARK: Between runs

    @Test func startingAfterAnUpdate() {
        var record = DesktopUpdate.Record()
        #expect(record.starts(v("0.1.0-alpha.2")) == .init(updatedTo: nil, failed: nil, restarted: false)) // the first run ever
        (record.installing, record.restarts) = (v("0.1.0-alpha.3"), true)
        #expect(record.starts(v("0.1.0-alpha.3")) == .init(updatedTo: v("0.1.0-alpha.3"), failed: nil, restarted: true))
        #expect(record.starts(v("0.1.0-alpha.3")) == .init(updatedTo: nil, failed: nil, restarted: false))
        // By hand or by a package manager, it is news as well.
        #expect(record.starts(v("0.1.0")).updatedTo == v("0.1.0"))
    }

    @Test func aVersionThatCouldNotBeInstalledIsNotFetchedAgainByItself() {
        var record = DesktopUpdate.Record()
        _ = record.starts(v("0.1.0"))
        record.installing = v("0.1.1")
        #expect(record.starts(v("0.1.0")).failed == v("0.1.1"))
        #expect(!record.downloads(v("0.1.1"), install: .setup))
        #expect(record.downloads(v("0.1.2"), install: .setup))
        #expect(record.starts(v("0.1.0")).failed == nil) // said once
        #expect(record.failed == v("0.1.1"))
        _ = record.starts(v("0.1.1"))
        #expect(record.failed == nil)
    }

    @Test func whenItLooks() {
        var record = DesktopUpdate.Record()
        #expect(record.isDue(now: now))
        record.checked = now.addingTimeInterval(-8 * 3600 + 1)
        #expect(!record.isDue(now: now))
        record.checked = now.addingTimeInterval(-8 * 3600)
        #expect(record.isDue(now: now))
        record.checked = now.addingTimeInterval(60) // the clock was set back
        #expect(record.isDue(now: now))
        record.mode = .off
        #expect(!record.isDue(now: now))
        #expect(!record.downloads(v("1.0.0"), install: .setup))
        record.mode = .tell
        #expect(record.isDue(now: now) && !record.downloads(v("1.0.0"), install: .setup))
        #expect(!DesktopUpdate.Record().downloads(v("1.0.0"), install: .package))
    }

    @Test func theRecordIsReadWhateverIsInIt() throws {
        let read = try JSONDecoder().decode(DesktopUpdate.Record.self, from: Data(#"{"mode":"sometimes","ran":"x","restarts":3}"#.utf8))
        #expect(read == DesktopUpdate.Record())
        var record = DesktopUpdate.Record(mode: .tell)
        (record.ran, record.failed, record.checked) = (v("0.1.0-alpha.2"), v("0.1.0"), now)
        #expect(try JSONDecoder().decode(DesktopUpdate.Record.self, from: JSONEncoder().encode(record)) == record)
    }

    @Test func lastCheck() {
        let zone = TimeZone(secondsFromGMT: 0)!
        #expect(DesktopUpdate.lastCheck(nil, updates: true, now: now, timeZone: zone) == "Not checked yet.")
        #expect(DesktopUpdate.lastCheck(now, updates: false, now: now, timeZone: zone) == "Development builds don’t update.")
        #expect(DesktopUpdate.lastCheck(now, updates: true, now: now, timeZone: zone) == "Last checked today at 20:26.")
        #expect(DesktopUpdate.lastCheck(now.addingTimeInterval(-86400), updates: true, now: now, timeZone: zone) == "Last checked 27 May at 20:26.")
    }

    // MARK: The window and the card

    @Test func theWindow() {
        let mine = v("0.1.0-alpha.2"), next = DesktopUpdate.Release(version: v("0.1.0-alpha.3"), notes: ["One"])
        func window(_ phase: DesktopUpdate.Phase, _ install: DesktopUpdate.Install = .setup) -> DesktopUpdate.Window { DesktopUpdate.window(phase, version: mine, install: install) }
        #expect(window(.checking).status == "Checking for updates…")
        #expect(window(.upToDate).status == "Your browser is up to date")
        #expect(window(.upToDate).plain == .init(title: "Close", action: .later))
        #expect(window(.found(next)).status == "You have v0.1.0-alpha.2. Would you like to download v0.1.0-alpha.3 now?")
        #expect(window(.found(next)).button == .init(title: "Download", action: .download))
        #expect(window(.found(next)).notes == ["One"])
        #expect(window(.found(next), .package).button?.action == .page)
        let half = window(.downloading(next, received: 50_000_000, expected: 200_000_000))
        #expect(half.progress == 0.25 && half.label == "50.0 MB of 200.0 MB")
        #expect(window(.downloading(next, received: 5, expected: -1)).progress == -1)
        #expect(window(.ready(next)).button == .init(title: "Install and Relaunch", action: .restart))
        #expect(window(.failed("No.", next)).button == .init(title: "Download Manually", action: .page))
        #expect(window(.failed("No.", nil)).button == nil)
    }

    @Test func theCard() {
        let next = DesktopUpdate.Release(version: v("0.1.1"), notes: [])
        #expect(DesktopUpdate.banner(.idle, dismissed: false, updatedTo: nil) == nil)
        #expect(DesktopUpdate.banner(.ready(next), dismissed: false, updatedTo: v("0.1.0")) == .init(title: "An update is ready!", subtitle: "Click to restart"))
        #expect(DesktopUpdate.banner(.found(next), dismissed: false, updatedTo: nil) == .init(title: "New Cra Version Available", subtitle: "Cra 0.1.1"))
        #expect(DesktopUpdate.banner(.ready(next), dismissed: true, updatedTo: nil) == nil)
        #expect(DesktopUpdate.banner(.downloading(next, received: 0, expected: 0), dismissed: false, updatedTo: nil) == nil)
        #expect(DesktopUpdate.banner(.failed("Unsigned.", next), dismissed: false, updatedTo: nil)?.title == "The update wasn’t installed")
        #expect(DesktopUpdate.banner(.failed("No network.", nil), dismissed: false, updatedTo: nil) == nil)
        #expect(DesktopUpdate.banner(.idle, dismissed: false, updatedTo: v("0.1.0"))?.title == "Cra updated!")
    }

    /// The Mac's rows, to Yor's own pages.
    @Test func theCardAfterAnUpdate() throws {
        let card = try #require(DesktopUpdate.banner(.idle, dismissed: false, updatedTo: v("0.1.0"), rows: UpdatedCardRow.rows(AppSettings())))
        #expect(card.subtitle.isEmpty && card.rows?.map(\.title) == ["What’s new", "Sponsor Cra", "Star on GitHub"])
        #expect(UpdatedCardRow.allCases.map { $0.desktopURL(version: "https://notes.example/") } == ["https://notes.example/", DesktopLinks.support, DesktopLinks.repository])
        var clicked = AppSettings()
        clicked.answerStarRow()
        #expect(DesktopUpdate.banner(.idle, dismissed: false, updatedTo: v("0.1.0"), rows: UpdatedCardRow.rows(clicked))?.rows?.count == 2)
    }

    /// BannerPalette's, on the purple it was measured on, on a pale space and on a dark one.
    @Test func theCardsTones() {
        func tones(_ theme: String, dark: Bool = false) -> BannerTones { BannerTones(theme: theme, dark: dark, ink: "ink", secondaryInk: "second", tertiaryInk: "third") }
        let purple = tones("#9E6EC4")
        #expect(purple.icon == "rgb(148 109 179)" && purple.title == "rgb(42 26 55)" && purple.tertiary == "rgb(42 26 55 / 0.36)" && purple.tile == "rgb(0 0 0 / 0.015)")
        #expect(purple.heart == "rgb(168 133 196 / 0.6)")
        // A yellow's symbols are still read on a white card.
        #expect(tones("#FFE45C").icon == "rgb(140 127 60)")
        let dark = tones("#9E6EC4", dark: true)
        #expect([dark.title, dark.secondary, dark.tertiary] == ["ink", "second", "third"] && dark.icon == dark.accent && dark.heart.hasSuffix(" / 0.45)"))
    }

    @Test func itsSettings() {
        func rows(_ updates: DesktopSettings.Updates?) -> [DesktopSettings.Row] { DesktopSettings.sections(.about, AppSettings(), updates: updates).first { $0.title == "Updates" }?.rows ?? [] }
        #expect(rows(nil).isEmpty)
        let shown = rows(.init(version: v("0.1.0-alpha.3"), mode: .tell, checked: "Not checked yet."))
        #expect(shown.map(\.id) == ["updates", "checkForUpdates"])
        #expect(shown[0].value == "tell" && shown[0].options?.map(\.value) == ["automatic", "tell", "off"])
        #expect(shown[1].title == "Cra 0.1.0-alpha.3" && shown[1].detail == "Not checked yet." && shown[1].busy == nil)
        #expect(rows(.init(version: nil, mode: .automatic, checked: "")).last?.busy == true)
        // It never says that it downloads what it doesn't.
        let version = v("0.1.0"), told = "Yor says when a version is out. You update it the way you installed it."
        #expect(rows(.init(version: version, mode: .automatic, install: .package, checked: ""))[0].detail == told && rows(.init(version: version, mode: .tell, install: .package, checked: ""))[0].detail == told)
        #expect(rows(.init(version: version, mode: .automatic, install: .deb, checked: ""))[0].detail.contains("password"))
        for mode in DesktopUpdate.Mode.allCases { #expect(rows(.init(version: version, mode: mode, install: .setup, checked: ""))[0].detail == mode.detail) }
    }
}
