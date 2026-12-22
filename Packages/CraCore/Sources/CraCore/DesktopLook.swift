import Foundation

/// The sizes the Windows and Linux interface draws with, as the CSS variables of `desktop/ui/src/look.css`. That file is
/// written from here and never by hand: `CRA_UPDATE_LOOK=1 scripts/test-core-linux.sh --filter DesktopLookTests`.
public enum DesktopLook {
    /// The Mac app's own (`CraMetrics` in Sources/Cra/UI/Theme.swift, which needs AppKit); the test compares them.
    public static let theme: [(name: String, value: Double)] = [
        ("sidebarDefaultWidth", 328), ("favicon", 16), ("indent", 16), ("rowInset", 8), ("rowLeading", 10),
        ("contentInset", 10), ("contentCornerRadius", 6), ("commandBarWidth", 766),
    ]
    /// Its sidebar's top (`SidebarTopBar`) and command bar (`CommandBarView`), measured in their files.
    public static let measured: [(name: String, value: Double, file: String, line: String)] = [
        ("barRowHeight", 46, "CommandBar/CommandBarView.swift", "static let rowHeight: CGFloat = 46"),
        ("barFieldHeight", 64, "CommandBar/CommandBarView.swift", "static let fieldHeight: CGFloat = 64"),
        ("barRowGap", 4, "CommandBar/CommandBarView.swift", "static let pitch = rowHeight + 4"),
    ]

    public static var css: String {
        let size = TabSize.arc
        let shared: [(String, Double)] = [
            ("rowHeight", size.rowHeight), ("rowSpacing", size.rowSpacing), ("rowFillInset", TabSize.fillInset),
            ("tabFillCorner", size.tabFillCorner), ("titleSize", size.textSize), ("tabTitleGap", SidebarRowLook.tabTitleGap),
            ("blankFaviconSide", SidebarRowLook.BlankFavicon.side), ("blankFaviconCorner", SidebarRowLook.BlankFavicon.corner),
            ("tileHeight", size.tileHeight), ("tileGap", FavoritesLayout.gap), ("tileCorner", size.tileCorner),
            ("tileFavicon", size.tileFavicon), ("spaceNameSize", size.spaceNameSize), ("dockCellWidth", SpaceDock.cellWidth), ("dockIconSize", SpaceDock.iconPointSize),
            ("toolbarHeight", Double(PaneBar.height)), ("commandFieldSize", CommandBarType.fieldSize),
            ("barTitleSize", CommandBarType.titleSize), ("addressHeight", CGFloat(TranslateURLLine.fieldHeight)),
            ("captionWidth", CGFloat(DesktopWindowButtons.width)), ("captionHeight", CGFloat(DesktopWindowButtons.height)),
            ("lightsLeading", CGFloat(TrafficLightLayout.leading)), ("lightsPitch", CGFloat(TrafficLightLayout.systemPitch(macOSMajor: 26))),
            ("cardCorner", SidebarFolderCards.cornerRadius(level: 0)), ("cardInnerCorner", SidebarFolderCards.cornerRadius(level: 1)),
            ("cardDeepCorner", SidebarFolderCards.cornerRadius(level: 2)), ("fieldCorner", 12),
        ].map { ($0.0, Double($0.1)) }
        let lines = (theme.map { ($0.name, $0.value) } + measured.map { ($0.name, $0.value) } + shared).sorted { $0.0 < $1.0 }.map { name, value in
            "  --\(name): \(value == value.rounded() ? String(Int(value)) : String(value))px;"
        }
        return "/* Written from CraCore's DesktopLook. Don't edit. */\n:root {\n" + lines.joined(separator: "\n") + "\n}\n"
    }
}
