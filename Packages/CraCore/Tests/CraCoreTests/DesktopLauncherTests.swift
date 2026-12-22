@testable import CraCore
import Foundation
import Testing

struct DesktopLauncherTests {
    let spaces = [(id: UUID(uuidString: "00000000-0000-0000-0000-000000000001")!, title: "Work"), (id: UUID(uuidString: "00000000-0000-0000-0000-000000000002")!, title: "A\\B\nC")]
    let system = "[Desktop Entry]\nName=Yor\nExec=/opt/cra/cra-browser %U\nActions=new-window;\n\n[Desktop Action new-window]\nName=New Window\nExec=/opt/cra/cra-browser --new-window\n"

    @Test func theJumpListHasTheLittleWindowThenTheSpaces() {
        #expect(DesktopLauncher.jumpList(spaces).map(\.name) == ["new-little-window", "space", "space"])
        #expect(DesktopLauncher.jumpList(spaces)[1] == .init(title: "Work", name: "space", value: spaces[0].id.uuidString))
        // One space is no choice, and a long list is cut.
        #expect(DesktopLauncher.rows([spaces[0]]).isEmpty)
        #expect(DesktopLauncher.rows((0 ..< 20).map { _ in (UUID(), "") }).count == DesktopLauncher.spaces)
    }

    @Test func aPackagesEntryIsCopiedWithTheSpaces() throws {
        guard case .write(let made) = DesktopLauncher.change(own: nil, system: system, folder: "/opt/cra", spaces: spaces) else { Issue.record("nothing written"); return }
        #expect(made.contains("Actions=new-window;space-\(spaces[0].id);space-\(spaces[1].id);\nTryExec=/opt/cra/cra-browser\n"))
        #expect(made.contains("[Desktop Action space-\(spaces[0].id)]\nName=Work\nExec=/opt/cra/cra-browser --space=\(spaces[0].id)\n"))
        #expect(made.contains("Name=A\\\\B C\n"))
        // Nothing to do the next time; the package's new one comes through; one space left, or no package, and the copy goes.
        #expect(DesktopLauncher.change(own: made, system: system, folder: "/opt/cra", spaces: spaces) == .none)
        let newer = system.replacingOccurrences(of: "Name=Yor", with: "Name=Yor 2")
        guard case .write(let next) = DesktopLauncher.change(own: made, system: newer, folder: "/opt/cra", spaces: spaces) else { Issue.record("the old one stays"); return }
        #expect(next == made.replacingOccurrences(of: "Name=Yor", with: "Name=Yor 2"))
        #expect(DesktopLauncher.change(own: made, system: system, folder: "/opt/cra", spaces: [spaces[0]]) == .remove)
        #expect(DesktopLauncher.change(own: made, system: nil, folder: "/opt/cra", spaces: spaces) == .remove)
    }

    @Test func theirOwnEntryIsChangedInPlaceAndAnothersNever() {
        let own = system.replacingOccurrences(of: "/opt/cra/cra-browser", with: "\"/home/a b/cra/cra-browser\"")
        guard case .write(let made) = DesktopLauncher.change(own: own, system: nil, folder: "/home/a b/cra", spaces: spaces) else { Issue.record("nothing written"); return }
        #expect(made.contains("Exec=\"/home/a b/cra/cra-browser\" --space=") && !made.contains("TryExec"))
        #expect(DesktopLauncher.change(own: made, system: nil, folder: "/home/a b/cra", spaces: spaces) == .none)
        #expect(DesktopLauncher.change(own: made, system: nil, folder: "/home/a b/cra", spaces: []) == .write(own))
        #expect(DesktopLauncher.change(own: own, system: system, folder: "/opt/cra", spaces: spaces) == .none)
        #expect(DesktopLauncher.change(own: nil, system: system, folder: "/tmp/.mount_Yor", spaces: spaces) == .none)
        #expect(DesktopLauncher.change(own: nil, system: nil, folder: "/opt/cra", spaces: spaces) == .none)
    }

    @Test func theIconSaysHowManyFilesDownload() {
        var downloads = DesktopDownloads()
        #expect(DownloadBadge(downloads.live) == DownloadBadge([]) && DownloadBadge([]).count == 0)
        for (id, state, received) in [(1, .running, 5), (2, .running, 0), (3, .failed, 9)] as [(UInt32, DesktopDownloads.Report.State, Int64)] {
            _ = downloads.report(.init(id: id, state: state, name: "a", path: "/a\(id)", received: received, total: 10), now: Date())
        }
        #expect(DownloadBadge(downloads.live).count == 2 && DownloadBadge(downloads.live).hundredths == 25)
    }
}
