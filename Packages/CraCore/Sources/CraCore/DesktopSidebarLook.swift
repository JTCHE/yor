import Foundation

/// The measures of what hangs from the Windows and Linux sidebar, for the interface (desktop/ui/src/hangs.json): a tab's
/// card (`TabHoverCard`), the button back to the open tab (`SidebarJumpButton`) and how long help waits (`ArcTooltipController`).
public enum DesktopSidebarLook {
    public static var json: String {
        func css(_ i: TabHoverCardTones.Ink) -> String {
            let c = DesktopPalette.css(i.rgb)
            return i.alpha < 1 ? "\(c.dropLast()) / \(i.alpha))" : c
        }
        let light = TabHoverCardTones(dark: false), dark = TabHoverCardTones(dark: true)
        func pair(_ tone: KeyPath<TabHoverCardTones, TabHoverCardTones.Ink>) -> String { "light-dark(\(css(light[keyPath: tone])), \(css(dark[keyPath: tone])))" }
        func ms(_ s: TimeInterval) -> String { String(Int((s * 1000).rounded())) }
        typealias M = TabHoverCardMetrics
        typealias J = SidebarJumpButton
        let card: [(String, CGFloat)] = [
            ("minWidth", M.minWidth), ("maxWidth", M.maxWidth), ("height", M.height), ("corner", M.corner), ("inset", M.titleInset), ("top", M.titleTop),
            ("size", M.titleSize), ("icon", M.iconSize), ("iconColumn", M.iconColumn), ("button", M.buttonSize), ("buttonCentre", M.buttonCenterY), ("glyph", M.glyphSize),
            ("openScale", TabHoverCardMotion.openScale), ("closeScale", TabHoverCardMotion.closeScale),
        ]
        let times = [("show", TabHoverCardMotion.showDelay), ("open", TabHoverCardMotion.openDuration), ("grace", TabHoverCardMotion.closeDelay), ("close", TabHoverCardMotion.closeDuration)]
        let tones = [("fill", pair(\.fill)), ("ring", pair(\.ring)), ("title", pair(\.title)), ("site", pair(\.site)), ("glyph", pair(\.glyph)), ("glyphOff", pair(\.glyphOff)),
                     ("buttonHover", pair(\.buttonHover)), ("shadow", "light-dark(rgb(0 0 0 / \(light.shadow)), rgb(0 0 0 / \(dark.shadow)))")]
        func hex(_ v: UInt32) -> String { String(format: "\"#%06X\"", v) }
        // FolderPreviewColors; the panel's blur is not there: the fill is the dark card's own.
        typealias F = DesktopFolderPreview.Look
        let day = FavoritePreviewTones(dark: false), night = FavoritePreviewTones(dark: true)
        func white(_ alpha: Double) -> String { "rgb(255 255 255 / \(alpha))" }
        let folder: [(String, Double)] = [("width", F.width), ("corner", F.corner), ("search", F.searchHeight), ("inset", Double(FolderPreviewRows.listInset)), ("pitch", Double(FolderPreviewRows.rowPitch)),
                                          ("row", F.rowFill), ("rowCorner", F.rowCorner), ("side", F.sideInset), ("icon", F.iconCentre), ("text", F.textX), ("gap", F.gap), ("window", F.windowInset), ("scale", F.hiddenScale)]
        let folderMs = [("show", F.openDelay), ("motion", F.motion), ("grace", F.closeGrace)]
        let folderTones = [("fill", "light-dark(\(css(day.fill)), \(css(night.fill)))"), ("edge", "light-dark(\(css(day.edge)), rgb(41 41 41))"), ("highlight", "light-dark(\(white(0.2)), \(white(0.1)))"),
                           ("title", "light-dark(\(css(day.text)), \(white(0.83)))"), ("secondary", "light-dark(\(css(day.secondary)), \(white(0.55)))"),
                           ("row", "light-dark(\(css(day.hover)), \(white(0.078)))"), ("line", "light-dark(\(css(day.line)), \(white(0.08)))")]
        // Beside a favorite or a pinned tab [FavoritePreviewCard].
        typealias P = FavoritePreviewMetrics
        let site: [(String, CGFloat)] = [("width", P.width), ("corner", 10), ("mail", P.mailRowHeight), ("page", P.pageRowHeight), ("inset", P.inset), ("hoverInset", P.hoverInset), ("button", P.buttonSize),
                                         ("buttonInset", P.buttonInset), ("buttonGap", P.buttonGap), ("hour", P.hourHeight), ("left", P.eventsLeft), ("right", P.eventsRight),
                                         ("openScale", FavoritePreviewMotion.openScale), ("closeScale", FavoritePreviewMotion.closeScale)]
        let siteMs = [("show", FavoritePreviewMotion.showDelay), ("open", FavoritePreviewMotion.openDuration), ("grace", FavoritePreviewMotion.closeDelay), ("close", FavoritePreviewMotion.closeDuration)]
        func both(_ tone: KeyPath<FavoritePreviewTones, FavoritePreviewTones.Ink>) -> String { "light-dark(\(css(day[keyPath: tone])), \(css(night[keyPath: tone])))" }
        let siteTones = [("fill", both(\.fill)), ("edge", both(\.edge)), ("line", both(\.line)), ("text", both(\.text)), ("secondary", both(\.secondary)), ("hover", both(\.hover)), ("now", both(\.now)),
                         ("muted", both(\.muted)), ("event", both(\.event)), ("eventHover", both(\.eventHover)), ("eventTime", both(\.eventTime)), ("gear", both(\.gear)), ("gearHover", both(\.gearHover)),
                         ("plus", both(\.plus)), ("plusHover", both(\.plusHover)), ("plusRing", both(\.plusRing)), ("glyph", both(\.glyph)),
                         ("buttonShadow", "light-dark(rgb(0 0 0 / \(day.buttonShadow)), rgb(0 0 0 / \(night.buttonShadow)))")]
        let object = { (rows: [String]) in "{ " + rows.joined(separator: ", ") + " }" }
        return """
        {
          "card": \(object(card.map { "\"\($0.0)\": \(Double($0.1))" })),
          "cardMs": \(object(times.map { "\"\($0.0)\": \(ms($0.1))" })),
          "cardTones": {
        \(tones.map { "    \"\($0.0)\": \"\($0.1)\"" }.joined(separator: ",\n"))
          },
          "folder": \(object(folder.map { "\"\($0.0)\": \($0.1)" })),
          "folderMs": \(object(folderMs.map { "\"\($0.0)\": \(ms($0.1))" })),
          "folderTones": {
        \(folderTones.map { "    \"\($0.0)\": \"\($0.1)\"" }.joined(separator: ",\n"))
          },
          "site": \(object(site.map { "\"\($0.0)\": \(Double($0.1))" })),
          "siteMs": \(object(siteMs.map { "\"\($0.0)\": \(ms($0.1))" })),
          "siteTones": {
        \(siteTones.map { "    \"\($0.0)\": \"\($0.1)\"" }.joined(separator: ",\n"))
          },
          "jump": { "side": \(J.diameter), "inset": \(J.inset), "fill": \(hex(J.fill)), "arrow": \(hex(J.arrow)), "arrowSize": \(J.arrowSize), "hover": \(J.hoverScale), "press": \(J.pressScale), "hoverMs": \(ms(J.hoverDuration)), "pressMs": \(ms(J.pressDuration)), "scrollMs": \(ms(J.scrollDuration)) },
          "tip": { "tabMs": \(ms(TabTooltip.delay)), "rename": "\(TabTooltip.renameHintText)" }
        }

        """
    }
}
