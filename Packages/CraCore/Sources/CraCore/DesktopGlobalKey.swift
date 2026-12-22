import Foundation

/// The Little Window's shortcut in every application on Windows and Linux (GlobalHotkey.swift on the Mac): which keys the
/// engine asks the system for, and what Settings says of the answer.
public enum DesktopGlobalKey {
    public static let setting = "littleWindowShortcutEverywhere", action = "newLittleWindow"

    /// The keys asked for: a Windows virtual key code, with 1 for Ctrl, 2 for Alt and 4 for Shift.
    public struct Key: Equatable, Sendable {
        public var code: Int
        public var modifiers: Int
        public var display: String
        /// In one number, as the engine takes it.
        public var number: Int { modifiers << 8 | code }
    }

    /// None: switched off, or New Little Window has no keys another application can do without (GlobalShortcut.registrable).
    public static func key(_ chords: [KeyChord], enabled: Bool) -> Key? {
        guard let chord = GlobalShortcut.registrable(chords, enabled: enabled) else { return nil }
        let press = DesktopKeys.press(for: chord)
        guard press.ctrl || press.alt, let code = DesktopKeys.code(of: press.key) else { return nil }
        return Key(code: code, modifiers: (press.ctrl ? 1 : 0) | (press.alt ? 2 : 0) | (press.shift ? 4 : 0), display: press.display)
    }

    /// The engine's answer.
    public enum Answer: String, Sendable {
        /// The keys are Cra's; another application has them; one of the person's keyboard layouts types a character with them
        /// (Ctrl+Alt is AltGr on Windows).
        case on, taken, typed
        /// Wayland: the desktop was asked, and only it knows; or it has no way to give an application a shortcut.
        case desktop, missing
    }

    public static func row(_ settings: AppSettings, chords: [KeyChord], answer: Answer?) -> DesktopSettings.Row {
        let on = settings.littleWindowShortcutEverywhere, value = on ? "on" : "off"
        guard let keys = key(chords, enabled: true)?.display else {
            return .init(id: setting, title: L10n.tr("Open Little Window with a shortcut in any app"), detail: L10n.tr("New Little Window has no shortcut that can work in every app. Give it one in Shortcuts."), value: value)
        }
        var row = DesktopSettings.Row(id: setting, title: L10n.tr("Open Little Window when I press \(keys) in any app"), detail: L10n.tr("\(keys) opens a Little Window from anywhere."), value: value)
        guard on else { return row }
        switch answer {
        case .on?, nil: break
        case .taken?: (row.detail, row.failed) = (L10n.tr("Another app already has \(keys). Pick other keys for New Little Window in Shortcuts."), true)
        case .typed?: (row.detail, row.failed) = (L10n.tr("\(keys) types a character on one of your keyboards. Pick other keys for New Little Window in Shortcuts."), true)
        case .desktop?: row.detail = L10n.tr("Yor asked your desktop for \(keys). It may ask you first, and its keyboard settings have the last word.")
        case .missing?: (row.detail, row.failed) = (L10n.tr("Your desktop doesn’t let apps have a shortcut everywhere. \(keys) works in Yor."), true)
        }
        return row
    }
}

extension DesktopKeys {
    /// The key's Windows virtual key code, as `key(code:)` reads it.
    static func code(of key: String) -> Int? {
        if let scalar = key.uppercased().unicodeScalars.first, key.count == 1, scalar.isASCII, CharacterSet.alphanumerics.contains(scalar) { return Int(scalar.value) }
        return codes.filter { $0.value == key }.keys.max()
    }
}
