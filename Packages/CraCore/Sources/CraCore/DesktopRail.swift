import Foundation

/// The Library's drawings and sizes for the Windows and Linux interface, as `desktop/ui/src/rail.json`: LibraryRailIcons'
/// pieces with their place in each frame, and LibraryGlyph's shapes. Written from here and never by hand, as look.css is.
public enum DesktopRail {
    struct File: Encodable { var icons: [String: Icon]; var tile: Tile; var glyph: Glyph; var width: Width; var cards: Cards }
    struct Icon: Encodable { var end: Int; var parts: [Part] }
    struct Part: Encodable {
        /// What it fills with the second colour, and hides behind it.
        var outline: String?
        var lines: String?
        var fills: String?
        var stroke: Double
        var gap: Double
        /// In each frame from the first: the matrix, and how much of it shows.
        var at: [[Double]]
        /// Lines that change form: theirs in each frame, and whether they are the outline too.
        var forms: [String]?
        var contour: Bool?
    }
    struct Tile: Encodable {
        var width, height, slot, floor, icon, box, gap, line, corner, pressed: Double
    }
    struct Glyph: Encodable {
        var box, star, triangle: String
        var rest, hovered: [Double]
        var dot, clip, omega, swap, back, oldScale, oldOpacity, newScale, settle: Double
    }
    struct Width: Encodable { var standard, rail, pageRoom, pageMinimum, minimum: Double }
    /// SpacesManagerMetrics (Sources/Cra/UI/Sidebar/SpacesManagerView.swift); the test compares them.
    struct Cards: Encodable { var card = 240.0, gap = 24.0, lead = 27.0, inset = 48.0, plus = 30.0, plusGap = 33.0, trail = 37.5 }

    #if !canImport(CoreGraphics)
    static func svg(_ path: CGPath) -> String {
        func n(_ v: CGFloat) -> String {
            let r = (Double(v) * 1000).rounded() / 1000
            return r == r.rounded() ? String(Int(r)) : String(r)
        }
        func p(_ points: CGPoint...) -> String { points.map { n($0.x) + " " + n($0.y) }.joined(separator: " ") }
        return path.elements.map {
            switch $0 {
            case .move(let a): "M" + p(a)
            case .line(let a): "L" + p(a)
            case .quad(let a, let b): "Q" + p(a, b)
            case .curve(let a, let b, let c): "C" + p(a, b, c)
            case .close: "Z"
            }
        }.joined()
    }

    static func icon(_ icon: LibraryRailIcon) -> Icon {
        let all = LibraryRailIcons.parts(icon), end = Int(icon.selectionEnd), frames = (Int(LibraryRailIcons.hoverStart)...end).map(Double.init)
        let round = { (v: Double) in (v * 10000).rounded() / 10000 }
        return .init(end: end, parts: all.enumerated().map { i, part in
            let changing = part.contour ?? part.shape
            return .init(outline: part.silhouette.map(svg), lines: changing == nil ? part.strokes.map(svg) : nil, fills: part.fills.map(svg),
                         stroke: Double(part.strokeWidth), gap: Double(part.gap),
                         at: frames.map { frame in
                             let t = LibraryRailIcons.transform(of: i, in: all, at: frame)
                             return [t.a, t.b, t.c, t.d, t.tx, t.ty].map { round(Double($0)) } + [round(min(1, max(0, part.opacity?.value(at: frame) ?? 1)))]
                         },
                         forms: changing.map { form in frames.map { svg(form($0)) } }, contour: part.contour == nil ? nil : true)
        })
    }

    public static var json: String {
        let pose = { (p: LibraryGlyph.Pose) in p.components.map { ($0 * 1000).rounded() / 1000 } }
        typealias T = LibraryRailTile
        typealias G = LibraryGlyph
        let file = File(icons: Dictionary(uniqueKeysWithValues: LibraryRailIcon.allCases.map { ($0.rawValue, icon($0)) }),
                        tile: .init(width: Double(T.size.width), height: Double(T.size.height), slot: Double(T.slotHeight), floor: Double(T.labelSlotFloor),
                                    icon: Double(T.arcIconSize), box: Double(T.iconBox), gap: Double(T.iconLabelGap), line: Double(T.labelLine),
                                    corner: Double(T.cornerRadius), pressed: Double(T.pressedInset)),
                        glyph: .init(box: svg(G.boxPath()), star: svg(G.starPath(center: .zero, angle: 0)), triangle: svg(G.trianglePath(center: .zero, angle: 0, scale: 1)),
                                     rest: pose(G.rest), hovered: pose(G.hovered), dot: Double(G.dotRadius), clip: Double(G.clipBottom), omega: G.omega, swap: G.swapTime,
                                     back: G.dotReturnTime, oldScale: G.oldTriangleScale, oldOpacity: G.oldTriangleOpacity, newScale: G.newTriangleScale, settle: G.settleTime),
                        width: .init(standard: LibraryWidth.standard, rail: LibraryWidth.rail, pageRoom: LibraryWidth.pageRoom, pageMinimum: LibraryWidth.pageMinimum,
                                     minimum: LibraryWidth.minimum), cards: .init())
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        return String(decoding: (try? encoder.encode(file)) ?? Data(), as: UTF8.self) + "\n"
    }
    #endif
}
