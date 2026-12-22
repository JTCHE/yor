import CraCore
import Foundation

/// An extension's side panel (ExtensionSidePanelController): the engine hands its requests here in place of opening Chrome's own
/// (webext_edits.py), and keeps the page of each panel; the interface draws the card (SidePanel.svelte).
extension Shell {
    private var sidePanelSplit: [UUID] { store.selectedTabID.map(store.paneTabIDs(for:)) ?? [] }

    var sidePanel: DesktopSidePanels.Shown? {
        guard little == nil else { return nil }
        // The panes that are side by side, a grid's columns too, keep their least width (ShellView.sidePanelPageMinimum).
        let columns = Set((split?.frames.values).map { $0.map { Int($0.x.rounded()) } } ?? []).count
        return sidePanels.shown(for: store.selectedTabID, split: sidePanelSplit, width: shared.extensionLook.panel,
                                gap: PageMargin.splitGap(margin: store.settings.pageMargin, fillsWindow: appearance?.fills == true),
                                paneMinimum: Double(SplitPaneLayout.Constants.minimumPaneLength), columns: columns)
    }

    var sidePanelPages: [DesktopSidePanels.Page]? {
        let pages = sidePanels.pages
        return pages.isEmpty ? nil : pages
    }

    /// The panels of tabs that are gone, or whose page was put to sleep.
    func trimSidePanels() {
        guard !sidePanels.panels.tabs.isEmpty else { return }
        sidePanels.keep { store.item($0)?.isTab == true && store.hasPage($0) }
    }

    func run(sidePanel command: ShellCommand) -> Bool {
        switch command.title {
        case "toggle", "open", "close":
            guard let id = command.text, let kind = command.title.flatMap(ExtensionSidePanelRequest.Kind.init(rawValue:)) else { return false }
            let request = ExtensionSidePanelRequest(extensionID: id, profile: command.profile ?? "Default", kind: kind, url: command.url ?? "", targetID: "")
            let tab = command.id ?? store.selectedTabID
            return sidePanels.take(.init(request, name: command.name ?? "", icon: command.state, everyTab: command.on == true), tab: tab, split: tab.map(store.paneTabIDs(for:)) ?? [])
        // From the engine: the extension is off, or no longer has one.
        case "gone":
            guard let id = command.text else { return false }
            sidePanels.drop(id, profile: command.profile ?? "Default")
        case "shut": return sidePanels.close(command.url ?? "")
        // The card's edge dragged: the width the interface gave it.
        case "width":
            guard let width = command.x, width.isFinite else { return false }
            shared.extensionLook.panel = min(ExtensionSidePanelWidth.maximum, max(ExtensionSidePanelWidth.minimum, width.rounded()))
        default: return false
        }
        return true
    }
}
