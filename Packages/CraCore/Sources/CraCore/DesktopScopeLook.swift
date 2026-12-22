import Foundation

/// The command bar's colours on Windows and Linux while a search is scoped (CommandBarView.applyResolved), as CSS.
public struct DesktopScopeLook: Encodable, Equatable, Sendable {
    /// The scope's pill: the site's colour, or the space's.
    public var pill: String
    /// The selected row and the field's selected text, in the site's colour: nil for the space's own.
    public var highlight: String?
    /// The whole bar's, with "Fill the command bar with the site’s color".
    public var fill: String?

    public static let fillAlpha = 0.97

    /// `siteColor`: "#RRGGBB" of the site searched, nil without one.
    public init(siteColor: String?, isSite: Bool, tones: CommandBarTones, fills: Bool, dark: Bool) {
        let own = (isSite ? siteColor : nil).flatMap(HexColor.components).map { ArcThemeData.Color(RGB($0.r, $0.g, $0.b)).css }
        highlight = own
        pill = own ?? ArcThemeData.Color(tones.selection.rgb).css
        guard isSite else { return }
        fill = ScopedSearchFill.fill(enabled: fills, siteColor: siteColor, space: tones.selection.rgb, dark: dark).map { ArcThemeData.Color($0, Self.fillAlpha).css }
    }
}
