import Foundation

/// Settings ▸ Shortcuts ▸ Pinned Tabs & Favorites (ShortcutsPane): the keys that show a pinned tab from any space, as this system
/// has them. keybindings.json keeps them as the Mac's chords.
public enum DesktopPinShortcuts {
    /// Every text field's own keys, which the Mac's Edit menu has, and Quit.
    static let taken: [(key: String, shift: Bool, name: String)] = [
        ("x", false, L10n.key("Cut")), ("c", false, L10n.key("Copy")), ("v", false, L10n.key("Paste")), ("a", false, L10n.key("Select All")),
        ("z", false, L10n.key("Undo")), ("z", true, L10n.key("Redo")), ("y", false, L10n.key("Redo")), ("q", false, L10n.key("Quit Cra")),
    ]

    /// The chord `press` is recorded as, or why it can't be `tab`'s. `commands`: the commands here with their keys; `tabs`: the
    /// tabs that have some; `title`: a tab's, nil for one that is no longer pinned.
    public static func record(_ press: DesktopKeys.Press, for tab: UUID, commands: [(name: String, keys: [DesktopKeys.Press])],
                              tabs: [(id: UUID, keys: [DesktopKeys.Press])], title: (UUID) -> String?) -> Result<KeyChord, Refused> {
        guard press.ctrl, let chord = DesktopKeys.chord(for: press), PinnedTabShortcut.accepts(chord) else {
            return .failure(.init(note: L10n.tr("Include Ctrl in your shortcut.")))
        }
        if let command = commands.first(where: { $0.keys.contains(press) })?.name ?? taken.first(where: { !press.alt && $0.key == press.key && $0.shift == press.shift }).map({ L10n.lookup($0.name) }) {
            return .failure(.init(note: used(by: command)))
        }
        return refusal(press, but: tab, tabs: tabs, title: title).map { .failure(.init(note: $0)) } ?? .success(chord)
    }

    /// Why `press` can't be a command's, or another tab's: a tab has it.
    public static func refusal(_ press: DesktopKeys.Press, but tab: UUID? = nil, tabs: [(id: UUID, keys: [DesktopKeys.Press])], title: (UUID) -> String?) -> String? {
        guard let other = tabs.first(where: { $0.id != tab && $0.keys.contains(press) }) else { return nil }
        return title(other.id).map(used(by:)) ?? L10n.tr("Remove this shortcut from Unavailable Tabs to use it here.")
    }

    public struct Refused: Error, Equatable { public var note: String }

    private static func used(by name: String) -> String { L10n.tr("“\(name)” already uses this shortcut.") }
}
