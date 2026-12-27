import CraCore
import Foundation

/// Edit Theme Color…: every change shows in the space at once and is written as the editor closes, as on the Mac.
extension Shell {
    private static let pageKey = "themeEditorPresetPage"

    func run(theme command: ShellCommand) -> Bool {
        switch command.do {
        case .openTheme:
            guard let space = command.id.flatMap(store.space) else { return false }
            openTheme(of: space)
        case .closeTheme: closeTheme()
        case .theme:
            guard var open = themeEditor, let action = Self.action(command), open.editor.run(action) else { return false }
            let before = themeEditor?.editor
            themeEditor = open
            if case .page(let page) = action { UserDefaults.standard.set(page, forKey: Self.pageKey) }
            if open.editor.theme != before?.theme {
                store.previewTheme(open.editor.theme, forSpace: open.space)
                if var page = creation, page.origin == open.space, page.run(.theme(open.editor.theme)) { creation = page }
            }
            // The sun and moon are Arc's View ▸ Appearance, websites included (#1144).
            if case .appearance(let pressed) = action { store.settings.websiteAppearance = store.settings.websiteAppearance.pressedInThemeEditor(pressed) }
        default: return false
        }
        return true
    }

    var lastThemePage: Int { UserDefaults.standard.integer(forKey: Self.pageKey) }

    func openTheme(of space: Space) {
        closeTheme()
        themeEditor = (space.id, DesktopThemeEditor(theme: space.theme, forcedDark: forcedDark,
                                                    lastPage: lastThemePage))
    }

    func closeTheme() {
        guard let open = themeEditor else { return }
        themeEditor = nil
        // The page for a new space keeps it.
        guard creation?.origin != open.space else { return }
        store.endThemePreview(forSpace: open.space, keep: true)
    }

    private static func action(_ command: ShellCommand) -> DesktopThemeEditor.Action? {
        let at = CGPoint(x: command.x ?? 0, y: command.y ?? 0)
        switch command.title {
        case "press": return .press(at)
        case "drag": return .drag(at)
        case "release": return .release
        case "swatch": return command.n.map { .swatch($0) }
        case "page": return command.n.map { .page($0) }
        case "add": return .add
        case "remove": return .remove
        case "appearance": return command.url.map { .appearance($0) }
        case "intensity": return command.x.map { .intensity($0) }
        case "turn": return command.x.map { .turn($0) }
        case "dialCentre": return .dialCentre
        case "hex": return command.url.map { .hex($0) }
        default: return nil
        }
    }
}
