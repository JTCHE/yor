import Foundation
import Testing
@testable import CraCore

/// Settings ▸ Sync as SyncSection.swift has it, without iCloud.
@Suite struct DesktopSyncTests {
    private static let now = Date(timeIntervalSince1970: 1_800_000_000)
    private func section(_ sync: DesktopSync) -> DesktopSettings.Section { sync.section(home: "/home/ada", now: Self.now) }

    @Test func offOffersAFolder() {
        let off = section(DesktopSync())
        #expect(off.title == "Sync")
        #expect(off.rows.map(\.title) == ["Sync through a folder in Dropbox, OneDrive or a similar service", "Settings file"])
        #expect(off.rows[0].button == "Use a Folder…" && off.rows[1].buttons?.map(\.title) == ["Export…", "Import…"])
        #expect(off.footnote == "Spaces, tabs, settings and shortcuts sync. Logins and history stay on each computer.")
        #expect(DesktopSync.Pick(rawValue: off.rows[0].id) == .sync)
        #expect(off.rows[1].buttons?.compactMap { DesktopSync.Pick(rawValue: $0.value) } == [.export, .import])
    }

    @Test func onSaysWhereAndWhen() {
        let on = section(DesktopSync(folder: "/home/ada/Sync", lastSync: Self.now - 125, otherDevices: ["Studio", "MacBook"], transferring: true))
        #expect(on.rows.map(\.title) == ["Sync folder", "Synced 2 minutes ago", "Settings file"])
        #expect(on.rows[0].detail == "~/Sync" && on.rows[0].button == "Stop Syncing")
        #expect(on.rows[1].note == "Also on Studio, MacBook" && on.rows[1].failed == false)
        #expect(on.rows[2].busy == true)
        #expect(section(DesktopSync(folder: "/home/adam")).rows[0].detail == "/home/adam")
    }

    @Test func aProblemComesFirst() {
        #expect(DesktopSync(folder: "/a", error: "Update Cra on this Mac to keep syncing.", asks: true).status(now: Self.now) == "Update Cra on this computer to keep syncing.")
        #expect(section(DesktopSync(folder: "/a", error: "x")).rows[1].failed == true)
        #expect(DesktopSync(folder: "/a", asks: true).status(now: Self.now) == "Waiting for your choice")
        #expect(DesktopSync(folder: "/a", arriving: true).status(now: Self.now) == "Waiting for your other computer’s sidebar to arrive…")
        #expect(DesktopSync(folder: "/a").status(now: Self.now) == "Not synced yet")
        #expect(section(DesktopSync(notice: "Settings imported.")).footnote == "Settings imported.")
    }

    @Test(arguments: [(0, "just now"), (1, "1 second ago"), (59, "59 seconds ago"), (60, "1 minute ago"), (7200, "2 hours ago"), (86400, "1 day ago"), (-5, "just now")])
    func ago(seconds: Int, said: String) { #expect(DesktopSync.ago(Self.now - TimeInterval(seconds), now: Self.now) == said) }

    /// Names that only begin with Mac stay.
    @Test func macsBecomeComputers() {
        #expect(DesktopSync.words("Your other Mac syncs with MacBook, and Macs wait.") == "Your other computer syncs with MacBook, and computers wait.")
    }

    @Test func theQuestionsNameWhatWasFound() {
        let found = SyncBundleSummary(device: "Studio", writtenAt: Self.now, spaces: 1, tabs: 2)
        let use = DesktopDialog.useOtherSidebar(found)
        #expect(use.title == "Use the sidebar from your other computer?")
        #expect(use.message.hasPrefix("Studio saved 1 space and 2 tabs on ") && use.message.contains("Using it replaces this computer’s sidebar") && use.message.hasSuffix("Keep Mine replaces it with this computer’s."))
        #expect(use.actions.buttons.map(\.title) == ["Use That Sidebar", "Keep Mine", "Cancel"])
        #expect(DesktopDialog.importSettings(found).actions.buttons.map(\.title) == ["Import", "Cancel"])
    }
}
