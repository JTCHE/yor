#if canImport(CoreGraphics)
import CoreGraphics
#else
import Foundation
#endif
import Foundation

/// Find in page on Windows and Linux: the bar over one page of a window (MainWindowController's find methods). It goes out of
/// sight with its page and comes back with it.
public struct DesktopFind: Equatable, Sendable {
    public let page: UUID
    /// The page's address as the bar opened: it closes as this changes.
    public private(set) var address: String
    public private(set) var query: String
    /// Nil until the page has answered.
    public private(set) var matches: Int?
    public private(set) var active = 0
    /// Goes up as the field is to take the keys.
    public private(set) var focus = 1
    private var loads = false

    public init(page: UUID, address: String, query: String) { (self.page, self.address, self.query) = (page, address, query) }

    /// Find again: the field takes the keys, over `text` when there is some.
    public mutating func opens(_ text: String?) {
        focus += 1
        if let text { types(text) }
    }

    /// The field's text. Whether it is another one, to search.
    @discardableResult
    public mutating func types(_ text: String) -> Bool {
        guard text != query else { return false }
        (query, matches, active) = (text, nil, 0)
        return true
    }

    public mutating func found(_ count: Int, active: Int) { (matches, self.active) = (max(0, count), max(0, active)) }

    /// The page is at `url`. Whether the bar closes.
    public mutating func moved(to url: String) -> Bool {
        defer { address = url }
        return FindAfterLoad.closesBar(leaving: address, for: url)
    }

    /// The page loads, or has loaded. Whether it is searched again: a reload's page has no marks.
    public mutating func loading(_ on: Bool) -> Bool {
        defer { loads = on }
        return loads && !on && !query.isEmpty
    }

    public var trailing: FindBarLayout.Trailing { FindBarLayout.trailing(query: query, matches: matches, active: active) }
}

/// The link under the pointer on Windows and Linux: LinkPreview's words, for the keys held.
public struct DesktopLink: Equatable, Sendable {
    public private(set) var page: UUID?
    public private(set) var address = ""
    /// cra_shell_key's: 1 Ctrl, 2 Alt, 4 Shift.
    public private(set) var held = 0

    public init() {}

    /// The pointer is on a link of `page`, or on none.
    public mutating func hovers(_ address: String, on page: UUID) {
        // A page that lost the pointer to another says so after it.
        if address.isEmpty, page != self.page { return }
        (self.page, self.address) = (address.isEmpty ? nil : page, address)
    }

    public mutating func gone(_ page: UUID) { if page == self.page { (self.page, address) = (nil, "") } }

    /// Whether what is shown may change with the keys.
    @discardableResult
    public mutating func holds(_ keys: Int) -> Bool {
        guard keys & 7 != held else { return false }
        held = keys & 7
        return page != nil
    }

    public func text(surface: LinkPreview.Surface, inGroup: Bool, incognito: Bool, settings: AppSettings) -> LinkPreview.Text {
        LinkPreview.text(address, modifiers: DesktopLittle.modifiers(held: held), surface: surface,
                         peekOnShiftClick: settings.peekOnShiftClick && !incognito, optionShiftOpensTab: settings.optionShiftClickOpensTabInGroup && inGroup,
                         optionCommandOpensLittleWindow: settings.littleWindowOnOptionCommandClick && !incognito)
    }
}

/// The measures of what the interface draws for a page (StatusBubbleView, FindBarView, BackForwardMenuView).
public enum DesktopPageLook {
    struct Link: Encodable { var height, inset, padding, max, show, hide, fadeIn, fadeOut, expand: Double }
    struct Find: Encodable { var width, height, inset, side, trailing, closeGap, textGap, arrowLine: Double; var arrowBox: [Double]; var up, down: String; var placeholder, none, red: String }
    struct History: Encodable { var width, row, padding, corner, rowInset, rowCorner, iconX, icon, stand, titleX, titleEnd, tail, tailHalf, tailMargin, gap: Double }
    struct Crash: Encodable { var face, code: [Double]; var gap, block, font: Double; var ground, ink: String }
    struct Look: Encodable { var link: Link; var find: Find; var history: History; var crash: Crash; var hold: Double }

    /// How long Back or Forward is held for its menu (ButtonHold.delay).
    public static let hold: TimeInterval = 0.75

    /// `desktop/ui/src/page.json`.
    public static var json: String {
        typealias F = FindBarLayout
        typealias H = BackForwardMenu.Layout
        let ms = { (s: Double) in (s * 1000).rounded() }
        // SVG's y goes down.
        let path = { (up: Bool) in F.Arrow.strokes(up: up).map { "M\($0.from.x) \(F.Arrow.box.height - $0.from.y)L\($0.to.x) \(F.Arrow.box.height - $0.to.y)" }.joined() }
        let red = F.notFoundRed
        typealias C = CrashedPage
        let grey = { (v: CGFloat) in let v = Int((v * 255).rounded()); return "rgb(\(v) \(v) \(v))" }
        let look = Look(
            link: .init(height: 24, inset: 6, padding: 10, max: Double(StatusBubbleStrip.maxWidth) - 12, show: ms(LinkPreviewFade.showDelay), hide: ms(LinkPreviewFade.hideDelay),
                        fadeIn: ms(LinkPreviewFade.fadeIn), fadeOut: ms(LinkPreviewFade.fadeOut), expand: ms(LinkPreview.expandDelay)),
            find: .init(width: Double(F.size.width), height: Double(F.size.height), inset: 10, side: Double(FindBarButtons.side), trailing: Double(FindBarButtons.trailingInset),
                        closeGap: Double(F.closeGap), textGap: Double(F.textGap), arrowLine: Double(F.Arrow.line), arrowBox: [Double(F.Arrow.box.width), Double(F.Arrow.box.height)],
                        up: path(true), down: path(false), placeholder: F.placeholder, none: F.notFound,
                        red: "rgb(\(Int((red.r * 255).rounded())) \(Int((red.g * 255).rounded())) \(Int((red.b * 255).rounded())))"),
            history: .init(width: Double(H.width), row: Double(H.rowHeight), padding: Double(H.padding), corner: Double(H.cornerRadius), rowInset: Double(H.rowInset),
                           rowCorner: Double(H.rowCornerRadius), iconX: Double(H.faviconX), icon: Double(H.faviconSize), stand: Double(H.placeholderSize), titleX: Double(H.titleX),
                           titleEnd: Double(H.titleTrailing), tail: Double(H.tailHeight), tailHalf: Double(H.tailHalfWidth), tailMargin: Double(H.tailMargin), gap: Double(H.gap)),
            crash: .init(face: [Double(C.face.width), Double(C.face.height)], code: [Double(C.codeInset.width), Double(C.codeInset.height)], gap: Double(C.gap), block: Double(C.block),
                         font: Double(C.fontSize), ground: grey(C.ground), ink: grey(C.ink)),
            hold: ms(hold))
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes, .prettyPrinted]
        return (try? encoder.encode(look)).map { String(decoding: $0, as: UTF8.self) + "\n" } ?? ""
    }
}
