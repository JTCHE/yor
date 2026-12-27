import CraCore
import Testing

struct DesktopSidebarRecoveryTests {
    /// Escape presses a button only when it is one that cancels: nothing but Start Fresh itself lets the sidebar go.
    @Test func onlyStartFreshLetsTheRestoredSidebarGo() {
        let asked = DesktopDialog.restoredSidebar
        #expect(asked.actions.buttons.count == 2 && asked.actions.buttons[1].role == .secondary && !asked.actions.buttons.contains { $0.role == .cancel })
        #expect(DesktopSidebarRecovery.startsFresh(answer: 1))
        for kept in [0, nil, 2] { #expect(!DesktopSidebarRecovery.startsFresh(answer: kept)) }
    }

    @Test func aSharedSidebarIsNotEmptiedForEveryComputer() {
        #expect(DesktopSidebarRecovery.asks(restored: true, syncs: false))
        #expect(!DesktopSidebarRecovery.asks(restored: true, syncs: true) && !DesktopSidebarRecovery.asks(restored: false, syncs: false))
    }
}
