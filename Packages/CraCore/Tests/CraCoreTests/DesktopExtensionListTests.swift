@testable import CraCore
import Foundation
import Testing

@Suite struct DesktopExtensionListTests {
    private let profiles: [DesktopExtensionList.Profile] = [.init(folder: "Default", name: "Personal"), .init(folder: "Profile W", name: "Work"), .init(folder: "Profile S", name: "School")]
    private func some() -> DesktopExtensionList {
        var it = DesktopExtensionList()
        _ = it.take([.init(id: "b", name: "Buoy", description: "Floats"), .init(id: "a", name: "anchor", store: false, folder: "/tmp/anchor")], of: "Default")
        _ = it.take([.init(id: "b", name: "Buoy", version: "2.0", on: false)], of: "Profile W")
        return it
    }

    @Test func eachProfileHasItsOwn() {
        let sections = some().sections(SharedExtensions(), profiles)
        #expect(sections.map(\.title) == ["Personal", "Work"])
        #expect(sections[0].rows.map(\.name) == ["anchor", "Buoy"])
        #expect(sections[0].rows.map(\.shares) == [nil, true], "an unpacked one is on this computer alone")
        #expect(sections[1].rows.map(\.version) == ["2.0"] && sections[1].rows[0].profile == "Profile W")
        #expect(some().sections(SharedExtensions(), [profiles[0]])[0].rows.allSatisfy { $0.shares == nil }, "nobody to share with")
    }

    @Test func aSharedOneIsOnTop() {
        var shares = SharedExtensions()
        shares.share("b", from: "Default", with: ["Profile W", "Profile S"])
        let row = some().sections(shares, profiles)[0].rows[0]
        #expect(some().sections(shares, profiles).map(\.title) == ["Shared across Profiles", "Personal"])
        #expect(row.lines == ["Shared with every profile · School gets it when one of its spaces opens", "Settings and sign-in from Personal"])
        #expect(row.on == true && row.profile == nil)
        #expect(row.menu?.map(\.title) == ["Personal (its settings)", "Work", "School"])
        #expect(row.menu?.map(\.off) == [true, nil, nil], "not out of the one whose data it is")
        #expect(row.canStop == false)
        shares.setIncluded("b", profile: "Profile W", false)
        shares.setIncluded("b", profile: "Profile S", false)
        #expect(some().sections(shares, profiles)[0].rows[0].stop == "Stop Sharing")
    }

    @Test func theSheetStartsWithThoseThatHaveIt() {
        let sheet = some().sheet("b", home: "Default", profiles)
        #expect(sheet?.profiles.map(\.title) == ["Personal (set up here)", "Work", "School"] && sheet?.profiles.map(\.on) == [true, true, false])
        #expect(some().sheet("a", home: "Default", profiles) == nil)
        #expect(some().askShare("b", home: "Default", with: ["Default", "Profile S"], profiles) == nil)
        #expect(some().askShare("b", home: "Default", with: ["Default", "Profile W"], profiles)?.title == "Use Personal’s “Buoy” in Work?")
        #expect(some().askInclude("b", home: "Default", profile: profiles[2], profiles) == nil)
        #expect(some().askInclude("b", home: "Default", profile: profiles[1], profiles) != nil)
    }

    /// A switch turned in chrome://extensions is told once; one Cra turns is not told.
    @Test func whatThePersonTurned() {
        var it = some()
        #expect(it.take([.init(id: "b", name: "Buoy", on: true)], of: "Profile W") == ["b"])
        #expect(it.take([.init(id: "b", name: "Buoy", on: true)], of: "Profile W").isEmpty)
        it.turned("b", false, in: "Profile W")
        #expect(it.off("b") == ["Profile W"])
        #expect(it.take([.init(id: "b", name: "Buoy", on: false)], of: "Profile W").isEmpty)
        it.keep(["Default"])
        #expect(it.has("b") == ["Default"])
    }

    @Test func whatChromiumKeeps() {
        var shares = SharedExtensions()
        shares.share("b", from: "Default", with: ["Profile W"])
        let told = DesktopExtensionList.told(shares, folders: profiles.map(\.folder))
        #expect(told.managed == ["Default": ["b"], "Profile W": ["b"]])
        #expect(told.storage == ["b": .init(home: "Default", profiles: ["Default", "Profile W"])])
    }
}
