import CraCore
import Foundation

/// Tells the engine the sidebar's order of the tabs, so extensions see them in it (Sources/Cra/Services/ExtensionTabs.swift, #2862):
/// ExtensionTabOrder decides what the order is and when the engine has to hear of it.
@MainActor
final class DesktopExtensionTabs {
    static let shared = DesktopExtensionTabs()

    private var order = ExtensionTabOrder()
    private var lookScheduled = false

    /// A page made `tab` without showing it: it keeps the index an extension gave it.
    func openedInBackground(_ tab: UUID) { order.openedInBackground(tab) }

    /// In a turn of its own, once for all the steps of a change, as one can come from inside the engine's own.
    fileprivate func scheduleLook() {
        guard !lookScheduled else { return }
        lookScheduled = true
        Task { @MainActor [weak self] in
            self?.lookScheduled = false
            if let shared = Shared.running { self?.look(shared) }
        }
    }

    private func look(_ shared: Shared) {
        let store = shared.store, windows = shared.browsers.keys.sorted { $0.uuidString < $1.uuidString }
        // The spaces, then an incognito or Blank Window's own.
        let spaces = store.orderedSpaces + windows.compactMap { window in
            store.isStandalone(window: window) ? store.space(store.focusedSpaceID(window: window)) : nil
        }
        let tabs = ExtensionTabOrder.tabs(live: Set(shared.pages.keys),
                                          containers: spaces.flatMap { [$0.favoritesContainerID, $0.pinnedContainerID, $0.todayContainerID] },
                                          parent: { store.item($0)?.parentID }, children: { store.item($0)?.children ?? [] })
        guard order.look(tabs, selected: windows.map { store.selectedTabID(in: store.focusedSpaceID(window: $0), window: $0) }) else { return }
        shared.tellEngine("orderPages", text: tabs.map(\.uuidString).joined(separator: "\n"))
    }
}

extension Shared {
    func startExtensionTabs() {
        store.onChange.append { DesktopExtensionTabs.shared.scheduleLook() }
        watch({ $0.loadedTurns }) { _ in DesktopExtensionTabs.shared.scheduleLook() }
    }
}
