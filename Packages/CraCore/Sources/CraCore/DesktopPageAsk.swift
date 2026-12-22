import Foundation

/// What a page or Chromium for it asks in Cra's sheet on Windows and Linux: its alert(), confirm() and prompt() over the page
/// itself, and "Save password?" over the window (engine/chromium/cra_desktop/page_asks.cc).
public struct DesktopPageAsk: Equatable, Sendable {
    /// content::JavaScriptDialogType; then navigator.share on Linux, which has no panel for it: `title` is the site, `message` the
    /// text or link, `prompt` its title.
    public enum Kind: Int, Sendable { case alert, confirm, prompt, share }

    /// The engine's number for it.
    public var n: Int
    public var kind: Kind
    /// Who asks, in Chromium's words ("a.test says"): never the page's own.
    public var title: String
    public var message: String
    public var prompt: String

    /// Nil for a kind there isn't, or with nobody named: Chromium then shows its own.
    public init?(n: Int, kind: Int, title: String, message: String, prompt: String) {
        guard let kind = Kind(rawValue: kind), !title.isEmpty else { return nil }
        (self.n, self.kind, self.title, self.message, self.prompt) = (n, kind, title, message, prompt)
    }

    /// The Mac's sheet for it (engine/chromium/cra/page_dialog_sheet.mm) in AppDialog's look.
    public var dialog: DesktopDialog {
        if kind == .share {
            return DesktopDialog(title: L10n.tr("Share from \(title)"), message: shownShare, actions: [DialogAction(L10n.tr("Copy")), DialogAction(L10n.tr("Email Link…"), role: .secondary), .cancel],
                                 icon: .none, messageSpacing: 10, buttonSpacing: 26)
        }
        return DesktopDialog(title: title, message: message, actions: kind == .alert ? [DialogAction(L10n.tr("OK"))] : [DialogAction(L10n.tr("OK")), .cancel],
                      icon: .none, input: kind == .prompt ? prompt : nil, messageSpacing: 10, inputSpacing: 16, buttonSpacing: 26)
    }

    /// What is shared, short enough for the sheet.
    private var shownShare: String {
        let all = [prompt, message == prompt ? "" : message].filter { !$0.isEmpty }.joined(separator: "\n")
        return all.count > 400 ? all.prefix(400) + "…" : all
    }

    /// navigator.share's text and link on their way out.
    public enum Way: Equatable, Sendable { case copy(String), mail(String) }
    public func way(button: Int) -> Way? {
        guard kind == .share else { return nil }
        switch button {
        case 0: return .copy(message)
        case 1: return PageShare.mail(title: prompt.isEmpty ? title : prompt, url: message).map(Way.mail)
        default: return nil
        }
    }

    /// What the engine takes for the button at `button`, or none.
    public static func answer(button: Int?) -> String { button == 0 ? "ok" : "cancel" }
}

extension DesktopDialog {
    /// PasswordSavePrompts.sheet.
    public static func savePassword(_ prompt: PasswordSavePrompt) -> DesktopDialog {
        .init(title: prompt.title, message: PasswordSavePrompt.message, actions: PasswordSavePrompt.actions, icon: .passwordKey)
    }
}

/// Settings ▸ Privacy ▸ DNS over HTTPS (PrivacyPane's SecureDNSRows) on Windows and Linux. Chromium holds the only copy.
public struct DesktopSecureDNS: Equatable, Sendable {
    public var prefs: SecureDNSPrefs
    /// A policy sets it.
    public var isManaged: Bool
    /// Custom… was picked, and nothing is typed yet.
    public var editsCustom = false
    public var problem: String?

    public init(prefs: SecureDNSPrefs, isManaged: Bool) { (self.prefs, self.isManaged) = (prefs, isManaged) }

    public static let row = "secureDNS", customRow = "secureDNSCustom"
    static let invalid = L10n.tr("Enter one or more https:// templates, like https://dns.example/dns-query{?dns}.")
    static let refused = L10n.tr("Cra couldn’t change secure DNS.")

    private static func value(_ choice: SecureDNSChoice) -> String {
        switch choice {
        case .automatic: "automatic"
        case .off: "off"
        case .custom: "custom"
        case .provider(let provider): provider.template
        }
    }

    private var shown: SecureDNSChoice { editsCustom ? .custom : prefs.choice }

    /// What to have Chromium set for `value` in the row `id`: nil when nothing changes yet, or it can't be.
    public mutating func pick(_ value: String, in id: String) -> SecureDNSPrefs? {
        guard !isManaged else { return nil }
        problem = nil
        if id == Self.customRow {
            guard let prefs = SecureDNSPrefs(.custom, custom: value) else {
                problem = Self.invalid
                return nil
            }
            return prefs
        }
        editsCustom = value == Self.value(.custom)
        switch value {
        case "automatic": return SecureDNSPrefs(.automatic)
        case "off": return SecureDNSPrefs(.off)
        default: return SecureDNSProvider.all.first { $0.template == value }.flatMap { SecureDNSPrefs(.provider($0)) }
        }
    }

    /// What Chromium holds now; `asked`: what it was just told to.
    public mutating func holds(_ new: SecureDNSPrefs, managed: Bool, asked: SecureDNSPrefs?) {
        (prefs, isManaged) = (new, managed)
        guard let asked else { return }
        if new == asked { editsCustom = false } else { problem = Self.refused }
    }

    public var rows: [DesktopSettings.Row] {
        let summary = SecureDNS(mode: prefs.mode, templates: prefs.templates).summary
        let detail = summary.isEmpty ? L10n.tr("Encrypted lookups of site addresses.") : (isManaged ? L10n.tr("Set by your organization. ") : "") + summary
        let options = [DesktopSettings.Option(value: "automatic", title: L10n.tr("Use System DNS (Default)")), .init(value: "off", title: L10n.tr("Off"))]
            + SecureDNSProvider.all.enumerated().map { .init(value: $1.template, title: $1.name, rule: $0 == 0 ? true : nil) }
            + [.init(value: "custom", title: L10n.tr("Custom…"), rule: true)]
        var rows = [DesktopSettings.Row(id: Self.row, title: "DNS over HTTPS", detail: detail, value: Self.value(shown), options: options, busy: isManaged ? true : nil)]
        if shown == .custom {
            rows.append(.init(id: Self.customRow, title: L10n.tr("Custom provider"), detail: "", value: prefs.choice == .custom ? prefs.templates : "",
                              busy: isManaged ? true : nil, placeholder: "https://dns.example/dns-query{?dns}"))
        }
        return rows
    }
}
