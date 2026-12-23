import CraCore
import Foundation

/// What pages ask in Cra's sheets (DesktopPageAsk): their own dialogs over the page, "Save password?" over the window; and
/// Chromium's secure DNS, which Settings shows.
extension Shell {
    /// Of the pages on screen, each over its own.
    func asksState(_ shown: [UUID]) -> [PageExtras.Ask]? {
        let asks = shown.compactMap { page in shared.pageAsks[page].map { PageExtras.Ask(page: page, n: $0.n, dialog: $0.dialog.look(held: false)) } }
        return asks.isEmpty ? nil : asks
    }

    /// Nil for another command. False: Chromium shows its own.
    func run(asks command: ShellCommand) -> Bool? {
        switch command.do {
        // `x`: DesktopPageAsk.Kind; `url`: what its field opens with.
        case .pageAsked:
            guard let id = command.id, let n = command.n, shared.pageAsks[id] == nil,
                  let ask = DesktopPageAsk(n: n, kind: Int(command.x ?? 0), title: command.title ?? "", message: command.text ?? "", prompt: command.url ?? "") else { return false }
            shared.pageAsks[id] = ask
            switcherAsks(on: id)
        case .pageAskGone:
            guard let id = command.id, shared.pageAsks[id]?.n == command.n else { return false }
            shared.pageAsks[id] = nil
        // `title`: the site; `text`: the name saved with it.
        case .passwordAsked:
            guard let n = command.n else { return false }
            return ask(.savePassword(PasswordSavePrompt(host: command.title ?? "", username: command.text ?? "")), password: n) { [shared] button, _ in
                shared.tellEngine("answerPassword", text: "\(PasswordSavePrompt.answer(button: button))", n: n)
            }
        case .passwordAskGone:
            guard let n = command.n, let shell = shared.windows.values.first(where: { $0.asking?.password == n }) else { return false }
            shell.asking = nil
        case .secureDNS:
            guard let mode = command.text else { return false }
            let now = SecureDNSPrefs(mode: mode, templates: command.title ?? "")
            var dns = shared.secureDNS ?? DesktopSecureDNS(prefs: now, isManaged: false)
            dns.holds(now, managed: command.on == true, asked: shared.dnsAsked)
            (shared.secureDNS, shared.dnsAsked) = (dns, nil)
        default: return nil
        }
        return true
    }

    /// The sheet over `page`: its button `n` pressed, with `text` in its field.
    func answer(page: UUID, _ command: ShellCommand) -> Bool {
        guard let button = command.n, let ask = shared.pageAsks[page], ask.dialog.takes(button, input: command.text, held: false) else { return false }
        shared.pageAsks[page] = nil
        if ask.kind == .share {
            switch ask.way(button: button) {
            case .copy(let text): order("copy", text: text)
            case .mail(let mail): order("mail", text: mail)
            case nil: return tellEngine(share: ask.n, done: false)
            }
            return tellEngine(share: ask.n, done: true)
        }
        shared.tellEngine("answerPage", text: DesktopPageAsk.answer(button: button), title: command.text ?? "", n: ask.n)
        return true
    }

    private func tellEngine(share n: Int, done: Bool) -> Bool {
        shared.tellEngine("answerPage", text: DesktopPageAsk.answer(button: done ? 0 : nil), n: n)
        return true
    }

    /// Privacy's sections with the secure DNS rows under "Always use secure connections", as on the Mac.
    func withSecureDNS(_ sections: [DesktopSettings.Section]) -> [DesktopSettings.Section] {
        guard let dns = shared.secureDNS, let at = sections.firstIndex(where: { $0.rows.contains { $0.id == "httpsOnly" } }) else { return sections }
        var sections = sections
        sections[at].rows += dns.rows
        sections[at].footnote = dns.problem
        return sections
    }

    func pick(secureDNS value: String, in row: String) -> Bool {
        guard var dns = shared.secureDNS, !dns.isManaged else { return false }
        let prefs = dns.pick(value, in: row)
        shared.secureDNS = dns
        guard let prefs else { return true }
        shared.dnsAsked = prefs
        shared.tellEngine("secureDNS", text: prefs.mode, title: prefs.templates)
        return true
    }
}

extension Shared {
    /// The keyboard goes to the sheet over the page in front as it comes, or as its tab does, and back to the page after.
    func watchPageAsks() {
        var last: [UUID: Int] = [:]
        watch({ shared in shared.windows.compactMapValues { shell in shell.shownPage.flatMap { shared.pageAsks[$0]?.n } } }, last: [:]) { [weak self] now in
            guard let self else { return }
            for (id, shell) in self.windows where now[id] != last[id] { shell.order(now[id] == nil ? "focusPage" : "focusInterface") }
            last = now
        }
    }
}
