import CraCore
import Foundation

/// AppDelegate+GraphicsFallback.swift: after crashes of the GPU process close together Chromium draws without it until Yor restarts,
/// and video drops frames (#2637). The engine says so at most once a run.
extension Shared {
    func offerGraphicsRelaunch() {
        // No window, or another question up: it waits for its turn.
        guard let shell = current, shell.ask(.graphics, answer: { [weak self, weak shell] n, _ in
            guard n == 0, let self, let shell else { return }
            // Asked first, as before an update's restart: relaunching cancels a running download.
            let running = (self.downloads.live + self.incognitoDownloads.live).contains { $0.running }
            guard let dialog = DesktopDialog.quit(QuitPrompt.on(source: .appMenu, downloadsRunning: running, warnBeforeQuitting: false)) else { return self.updates.reopen(self) }
            shell.ask(dialog) { [weak self] n, _ in if n == 0, let self { self.updates.reopen(self) } }
        }) else {
            Task { @MainActor [weak self] in
                try? await Task.sleep(for: .seconds(5))
                self?.offerGraphicsRelaunch()
            }
            return
        }
    }
}
