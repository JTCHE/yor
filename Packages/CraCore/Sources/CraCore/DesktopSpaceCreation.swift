import Foundation

/// Arc's "Create a Space" page in the sidebar of Windows and Linux (`SpaceCreationView` on the Mac): the draft while it is up, where
/// it was opened, and what leaving it does.
public struct DesktopSpaceCreation: Equatable {
    public enum Step: Equatable {
        case name(String), icon(SpaceIcon, tinted: Bool), theme(SpaceTheme), profile(UUID?), engine(String?)
        /// Create Space: the page's animation begins, and the space is made at its end.
        case create
    }
    public enum Leaving: Equatable {
        /// Before Create Space, as Cancel.
        case cancels
        /// Once Create Space was pressed the space is made, and the window stays where it went.
        case makes
    }

    /// The page itself, for the icon picker, which asks for what it changes by its id.
    public let id: UUID
    public private(set) var draft: SpaceCreationDraft
    /// The space whose place it takes, and whose colours it borrows.
    public let origin: UUID
    /// A picture is drawn in the theme's ink.
    public private(set) var tinted = false
    /// Create Space was pressed.
    public private(set) var making = false

    public init(id: UUID = UUID(), draft: SpaceCreationDraft, origin: UUID) {
        (self.id, self.draft, self.origin) = (id, draft, origin)
    }

    /// False: it changes nothing any more, or the space has no name yet.
    public mutating func run(_ step: Step) -> Bool {
        guard !making else { return false }
        switch step {
        case .name(let name): draft.title = name
        case .icon(let icon, let tinted):
            draft.icon = icon
            self.tinted = icon.image != nil && tinted
        case .theme(let theme): (draft.theme, draft.themeChosen) = (theme, true)
        case .profile(let profile): draft.profile = profile
        case .engine(let keyword): draft.searchEngine = keyword
        case .create:
            guard draft.canCreate else { return false }
            making = true
        }
        return true
    }

    /// The window is in `space` now: nil while that is still the page's own.
    public func left(for space: UUID) -> Leaving? { space == origin ? nil : making ? .makes : .cancels }

    /// Create Space's own colour, a deep and full shade of the theme's first (`SpaceCreationView.buttonColor`).
    public static func button(_ first: RGB, dark: Bool) -> RGB {
        let (h, s, v) = SpaceTheme.hsb(first.r, first.g, first.b)
        guard s > 0.08 else { return dark ? RGB(0.92, 0.92, 0.92) : RGB(0.12, 0.12, 0.12) }
        let o = SpaceTheme.rgb(h: h, s: min(1, s * 1.6 + 0.2), v: v < 0.4 ? 0.9 : 0.62)
        return RGB(o.0, o.1, o.2)
    }

    public static func button(theme: SpaceTheme, systemDark: Bool, forcedDark: Bool? = nil, translucent: Bool = false) -> String {
        let head = DesktopPalette.head(theme: theme, systemDark: systemDark, forcedDark: forcedDark, translucent: translucent)
        return DesktopPalette.css(button(head.colour, dark: head.dark))
    }

    // MARK: What the interface draws, as `desktop/ui/src/newSpace.json`

    /// The page's measures, and Create Space's animation, a frame every `step` seconds: how far of the way the cards are, their
    /// turn, then each face's width, height and opacity, and the glow.
    public static var json: String {
        typealias L = SpaceCreationLayout
        typealias A = SpaceCreationAnimation
        let round = { (n: Double) in (n * 10000).rounded() / 10000 }
        let numbers: [(String, Double)] = [
            ("inset", L.inset), ("pictureTop", L.pictureTop), ("pictureWidth", L.pictureSize.width), ("pictureHeight", L.pictureSize.height),
            ("titleTop", L.titleTop), ("titleFont", L.titleFont), ("subtitleTop", L.subtitleTop), ("subtitleFont", L.subtitleFont), ("subtitleLine", L.subtitleLine), ("subtitleGap", L.subtitleGap),
            ("textFont", L.textFont), ("fieldHeight", L.fieldHeight), ("fieldGap", L.fieldGap), ("rowHeight", L.rowHeight), ("rowGap", L.rowGap), ("corner", L.cornerRadius),
            ("iconSide", L.iconSide), ("iconCorner", L.iconRadius), ("iconDash", L.iconDash), ("iconInset", L.iconInset), ("textInset", L.textInset),
            ("pillHeight", L.pillHeight), ("pillGap", L.pillGap), ("infoSide", L.infoSide), ("infoInset", L.infoInset), ("glyphInset", L.rowGlyphInset),
            ("stackedRow", L.stackedRowHeight), ("stackedLabel", L.stackedLabelCentre), ("stackedPillTop", L.stackedPillTop), ("stackedPill", L.stackedPillHeight), ("stackedInset", L.stackedPillInset),
            ("buttonHeight", L.buttonHeight), ("buttonBottom", L.buttonBottom), ("buttonPressed", L.buttonScale(enabled: true, pressed: true)), ("cancelCentre", L.cancelCentre), ("actionFont", L.actionFont), ("cancelFont", L.secondaryActionFont),
            ("slide", A.partSlide), ("slideTime", A.partSlideTime), ("fade", A.partFade), ("perspective", A.perspective),
            ("cardWidth", A.cardSize.width), ("cardHeight", A.cardSize.height), ("cardCorner", A.cardRadius), ("cardIcon", A.cardIcon), ("cardDown", 13.5), ("done", A.done), ("step", step),
        ].map { ($0.0, Double($0.1)) }
        let leaves: [(String, Double)] = [("theme", A.themeRowStart), ("profile", A.profileRowStart), ("field", A.fieldStart), ("subtitle", A.subtitleStart), ("title", A.titleStart)]
        let widths = [260.0, 227, 190].map { (width: Double) -> String in
            let density = L.Density(sidebarWidth: width)
            let parts = [("upTo", "\(Int(width))"), ("glyphs", "\(density.showsRowGlyphs)"), ("label", "\(round(density.rowLabelInset))"), ("stacks", "\(density.stacksPills)")]
            return "{ " + parts.map { "\"\($0.0)\": \($0.1)" }.joined(separator: ", ") + " }"
        }
        let frames = (0...Int((A.done / step).rounded())).map { (n: Int) -> String in
            let t = Double(n) * step, p = A.drop(at: t)
            let glow = t < A.glow.lowerBound ? -1 : 100 * A.progress(A.glow, at: t)
            let all: [Double] = [p, A.turn(at: t), Double(A.pictureScaleX(at: p)), Double(A.pictureHeight(at: p)), A.pictureOpacity(at: t),
                                 Double(A.cardScaleX(at: p)), Double(A.height(at: p)), A.cardOpacity(at: t), glow]
            return "[" + all.map { "\(round($0))" }.joined(separator: ", ") + "]"
        }
        let pairs = { (of: [(String, Double)]) in of.map { "\"\($0.0)\": \(round($0.1))" }.joined(separator: ", ") }
        return "{\n" + numbers.map { "  \"\($0.0)\": \(round($0.1)),\n" }.joined()
            + "  \"leaves\": { \(pairs(leaves)) },\n  \"widths\": [\(widths.joined(separator: ", "))],\n  \"frames\": [\n    \(frames.joined(separator: ",\n    "))\n  ]\n}\n"
    }
    static let step = 1.0 / 40
}
