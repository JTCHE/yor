#if !canImport(Darwin)
/// Whether the keyboard layout can type a character (App/KeyboardLayoutCharacters.swift asks macOS). The engine reports
/// keys by the character they type, so every one it reports can be typed.
@MainActor
enum KeyboardLayoutCharacters {
    static let types: (String) -> Bool = { _ in true }
}
#endif
