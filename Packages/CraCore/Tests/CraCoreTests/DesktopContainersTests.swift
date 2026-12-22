import CraCore
import Foundation
import Testing

@Suite("Containers on Windows and Linux")
struct DesktopContainersTests {
    private let work = UUID(), home = UUID()
    private var list: [TabContainer] {
        [.init(id: home, name: "Home", color: .blue), .init(name: "Shop", color: .pink), .init(name: "Desk", color: .red, profileID: work)]
    }

    @Test func aSpaceListsItsProfiles() throws {
        let menu = try #require(DesktopContainers.menu(profile: nil, incognito: false, enabled: true, usual: home, in: list))
        #expect(menu.list.map(\.name) == ["Home", "Shop"] && menu.list.map(\.color) == ["#37ADFF", "#FF4BDA"] && menu.usual == home && menu.off == nil)
        let other = try #require(DesktopContainers.menu(profile: work, incognito: false, enabled: true, usual: home, in: list))
        #expect(other.list.map(\.name) == ["Desk"] && other.usual == nil)
        #expect(DesktopContainers.menu(profile: nil, incognito: true, enabled: true, usual: nil, in: list) == nil)
        // A tab still in one keeps the row to leave it.
        #expect(DesktopContainers.menu(profile: nil, incognito: false, enabled: false, usual: nil, in: list)?.off == true)
    }

    @Test func theNextOneTakesAColourOfItsOwn() {
        #expect(DesktopContainers.next(after: 2, used: list) == ("Container 3", .turquoise))
        #expect(DesktopContainers.next(after: 8, used: TabContainer.Color.allCases.map { .init(name: "", color: $0) }).color == .blue)
    }

    @Test func settingsNamesTheProfilesOnceThereAreSome() {
        let alone = DesktopContainers.page([(nil, "Default")], containers: list)
        #expect(alone.cards.count == 1 && alone.cards[0].title == nil && alone.cards[0].rows.map(\.name) == ["Home", "Shop"] && alone.cards[0].add == "Add Container to Default")
        let both = DesktopContainers.page([(nil, "Default"), (work, "Work")], containers: list)
        #expect(both.cards.map(\.title) == ["Default", "Work"] && both.cards[1].rows.map(\.name) == ["Desk"] && both.cards[1].profile == work)
        #expect(both.colours.map(\.title) == TabContainer.Color.allCases.map(\.title) && both.colours.first?.color == "#37ADFF")
        let row = DesktopSettings.sections(.containers, AppSettings()).flatMap(\.rows)
        #expect(row.map(\.id) == ["tabContainersEnabled"] && row.first?.value == "on")
        #expect(DesktopSettings.setting("tabContainersEnabled", to: "off", in: AppSettings())?.tabContainersEnabled == false)
    }

    /// Whole sentences, that say what the Mac's do.
    @Test(arguments: [1, 3], ["Base", nil]) func theQuestionIsTheMacs(tabs: Int, target: String?) {
        let mac = SpaceContainerRule.question(space: "Desk", profile: "Work", containerProfile: "Default", tabs: tabs, target: target)
        let look = DesktopContainers.question(space: "Desk", profile: "Work", containerProfile: "Default", tabs: tabs, target: target).look(held: false)
        #expect(look.title == mac.title && look.message == mac.message && Set(look.buttons.map(\.title)) == [mac.move, mac.keep])
    }

    @Test func aLinkAsksFirst() {
        let known = DesktopContainers.offer("ext+container:name=home&url=https%3A%2F%2Fexample.com%2Fa", containers: list)
        #expect(known.link?.url == "https://example.com/a" && known.dialog.title == "Open example.com in “Home”?" && known.dialog.message.contains("with its sign-ins"))
        let new = DesktopContainers.offer("ext+container:name=Bank&url=https%3A%2F%2Fexample.com", containers: list)
        #expect(new.link != nil && new.dialog.title == "Open example.com in “Bank”?" && new.dialog.message.contains("Cra makes it"))
        let bad = DesktopContainers.offer("ext+container:name=Bank&url=file%3A%2F%2F%2Fetc", containers: list)
        #expect(bad.link == nil && bad.dialog.title == "Cra Can’t Open This Container Link")
    }

    // MARK: Extensions

    private let a = String(repeating: "a", count: 32), b = String(repeating: "b", count: 32), c = String(repeating: "c", count: 32)

    @Test func aContainerGetsWhatTheProfilesHave() {
        let wanted = DesktopContainers.wanted(listed: ["Default": [.init(id: a, name: "A", on: false), .init(id: "x", name: "Mine", store: false)]], onDisk: ["Default": [c], "Profile 1": [b]])
        #expect(wanted.has == [a, b] && wanted.off == [a] && wanted.sure == [a] && wanted.installedIn == [a: ["Default"], b: ["Profile 1"]])
        let folder = "Container \(home.uuidString)"
        let record = ContainerExtensions(installed: [folder: [c]])
        let plan = DesktopContainers.plan(record, container: folder, wanted, holds: [.init(id: a, name: "A"), .init(id: b, name: "B", on: false), .init(id: c, name: "C")], refused: [])
        // B is off in the container; nobody knows yet whether Profile 1 has it on.
        #expect(plan == .init(uninstall: [c], turnOff: [a]))
        #expect(DesktopContainers.plan(.init(), container: folder, wanted, holds: [], refused: [b]).install == [a])
    }

    @Test func andOneProfilesData() {
        let folder = "Container \(home.uuidString)"
        let wanted = DesktopContainers.wanted(listed: ["Default": [], "Profile 1": [.init(id: a, name: "A")]], onDisk: [:])
        let told = DesktopExtensionList.told(.init(), folders: ["Default", "Profile 1"], containers: [folder], wanted)
        #expect(told.managed[folder] == [a] && told.storage[a]?.home == "Profile 1" && told.storage[a]?.profiles == [folder, "Profile 1"])
        #expect(DesktopExtensionList.told(.init(), folders: ["Default", "Profile 1"], containers: [], wanted) == DesktopExtensionList.told(.init(), folders: ["Default", "Profile 1"]))
    }

    @Test func readsWhatAFolderKeeps() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        for path in ["\(a)/1.0_0", b, "Temp/1.0_0"] { try FileManager.default.createDirectory(at: folder.appendingPathComponent("Extensions/\(path)"), withIntermediateDirectories: true) }
        #expect(DesktopContainers.extensions(inProfileFolder: folder) == [a])
        #expect(DesktopContainers.extensions(inProfileFolder: folder.appendingPathComponent("none")).isEmpty)
    }

    /// An extension a profile runs from a folder goes to its containers too, from that folder, and stays there while another
    /// profile hasn't said what it has.
    @Test func anUnpackedExtensionGoesToItsContainers() {
        let own = DesktopExtensionList.Installed(id: "mine", name: "Mine", store: false, folder: "/home/crab/mine")
        let wanted = DesktopContainers.wanted(listed: ["Default": [own]], onDisk: [:])
        #expect(wanted.folders == ["mine": "/home/crab/mine"])
        #expect(DesktopContainers.plan(.init(), container: "Container A", wanted, holds: [], refused: []).install == ["mine"])
        var record = ContainerExtensions()
        record.settle(container: "Container A", wanted: ["mine"], containerHas: ["mine"])
        let unsaid = DesktopContainers.wanted(listed: [:], onDisk: ["Default": []])
        #expect(DesktopContainers.plan(record, container: "Container A", unsaid, holds: [own], refused: []).uninstall.isEmpty)
        let gone = DesktopContainers.wanted(listed: ["Default": []], onDisk: [:])
        #expect(DesktopContainers.plan(record, container: "Container A", gone, holds: [own], refused: []).uninstall == ["mine"])
    }
}
