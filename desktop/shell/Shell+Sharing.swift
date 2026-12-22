import CraCore
import Foundation

/// The marks of a tab a call shares, and "Share this tab instead" on the others (TabSharing, MainWindowController.shareTabInstead).
extension Shell {
    /// The page on screen a call shares: its card has the yellow ring.
    var sharing: UUID? {
        guard !shared.sharedTabs.isEmpty, let selected = store.selectedTabID else { return nil }
        return store.paneTabIDs(for: selected).first {
            TabSharing.paneRing(panes: 1, focused: $0 == selected, shared: shared.sharedTabs.contains($0), fullscreen: false) == .shared
        }
    }

    func run(sharing command: ShellCommand) -> Bool {
        guard let id = command.id else { return false }
        if command.do == .pageSharing {
            shared.sharing(id, on: command.on == true, instead: command.n == 1)
            return true
        }
        guard shared.insteadTabs.contains(id), !shared.sharedTabs.contains(id) else { return false }
        shared.tellEngine("shareInstead", id: id, title: shared.awaits { [weak self] done in
            if done == "true" { self?.store.selectTab(id) }
        })
        return true
    }
}

extension Shared {
    func sharing(_ id: UUID, on: Bool, instead: Bool) {
        if on != sharedTabs.contains(id) { if on { sharedTabs.insert(id) } else { sharedTabs.remove(id) } }
        if instead != insteadTabs.contains(id) { if instead { insteadTabs.insert(id) } else { insteadTabs.remove(id) } }
    }
}
