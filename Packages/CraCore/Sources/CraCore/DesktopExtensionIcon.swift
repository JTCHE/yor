import Foundation

/// How a pinned extension's button draws on Windows and Linux: ExtensionStore.IconStyle, in the Mac's own file, and the
/// rows of ExtensionsMenu.iconMenu. The interface draws it (extensionIcons.svelte.ts).
public struct DesktopExtensionIcon: Codable, Equatable, Sendable {
    public var monochrome = false
    public var symbol: String?
    public var imageFile: String?
    public init(monochrome: Bool = false, symbol: String? = nil, imageFile: String? = nil) { (self.monochrome, self.symbol, self.imageFile) = (monochrome, symbol, imageFile) }

    /// ExtensionStore.iconSymbols.
    public static let symbols = ["shield.lefthalf.filled", "lock.shield", "key", "lock", "person.badge.key", "eye.slash", "hand.raised", "checkmark.shield", "bolt", "star", "bookmark",
                                 "doc.text", "paintbrush", "globe", "puzzlepiece.extension"]
    /// What starts a row's action. The picture comes back as `image`, chosen by the interface.
    public static let action = "icon:", choose = "icon:choose", image = "icon:image"
    static let original = "icon:original", plain = "icon:monochrome", drawn = "icon:symbol:"

    public var menu: [[DesktopExtensions.MenuItem]] {
        func row(_ action: String, _ title: String, _ on: Bool, _ under: [[DesktopExtensions.MenuItem]]? = nil) -> DesktopExtensions.MenuItem { .init(action: action, title: title, on: on ? true : nil, under: under) }
        return [[row(Self.original, L10n.tr("Original Icon"), self == .init()), row(Self.plain, L10n.tr("Monochrome"), monochrome && symbol == nil)],
                [row("", L10n.tr("Symbol"), symbol != nil, [Self.symbols.map { row(Self.drawn + $0, $0, symbol == $0) }]), row(Self.choose, L10n.tr("Choose Image…"), imageFile != nil)]]
    }

    /// The style after a row was clicked; nil for one that isn't here.
    public func after(_ action: String) -> Self? {
        switch action {
        case Self.original: return .init()
        case Self.plain: return .init(monochrome: !monochrome, imageFile: imageFile)
        case _ where action.hasPrefix(Self.drawn):
            let name = String(action.dropFirst(Self.drawn.count))
            return Self.symbols.contains(name) ? .init(monochrome: monochrome, symbol: name) : nil
        default: return nil
        }
    }

    /// The picture's file: a new name each time, the old one goes once nothing points at it.
    public static func file(for id: String, turn: String) -> String { "\(id)-\(turn.prefix(8)).png" }
}
