import Foundation

/// The Mac's numbers for the panels that hang from an address (SidebarAddressPanel, DeveloperBarPanel), as the interface of Windows and Linux reads them.
public enum DesktopAddressLook {
    public static var json: String {
        typealias S = SidebarAddressPanel
        typealias D = DeveloperBarPanel
        let line = { (name: String, rows: [(String, Double)]) in "  \"\(name)\": { " + rows.map { "\"\($0.0)\": \($0.1)" }.joined(separator: ", ") + " }" }
        return "{\n" + line("sidebar", [("fieldMin", S.fieldMin), ("fieldMax", S.fieldMax), ("chrome", S.chrome + S.caretRoom), ("margin", S.windowMargin), ("input", S.inputHeight), ("row", S.rowHeight),
                                       ("gap", S.rowGap), ("top", S.rowsTop), ("bottom", S.bottomPadding), ("corner", S.cornerRadius), ("size", S.fontSize)]) + ",\n"
            + line("toolbar", [("row", D.rowHeight), ("gap", D.rowGap), ("top", D.rowsTop), ("bottom", D.bottomPadding), ("corner", D.bottomRadius)]) + "\n}\n"
    }
}
