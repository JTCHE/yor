#if canImport(CoreGraphics)
import CoreGraphics
#endif
import Foundation

/// Text in the capture editor (Capture ▸ Edit), as Arc's (#2154, giladgd's recording of Arc 1.178 at 1x): bold and white,
/// centred, on a black band that hugs each line and rounds every corner where two lines differ in width, so it reads on
/// any page. A new box is as wide as its placeholder and wraps there until an edge is dragged. An easel's own text has none
/// of this. Cra's was the easel's plain text, black or white by the appearance, whatever was behind it.
extension Easel {
    public enum CaptureText {
        public static let size: Double = 24
        /// The band's room on both sides of a line.
        public static let padding: CGFloat = 7
        public static let cornerRadius: CGFloat = 8
        /// How strongly an empty box's placeholder shows, white like the text (Cra's own: Arc selects its words instead).
        public static let placeholderOpacity: CGFloat = 0.6

        /// A new box's width, for a placeholder that measures `placeholder` points.
        public static func boxWidth(placeholder: Double) -> Double { placeholder.rounded(.up) + 2 * Double(padding) }

        /// A new, empty box at `p`: its left edge there and centred on it from top to bottom, as on an easel.
        public static func newText(at p: Point, placeholder: Double, lineHeight: Double) -> Item {
            var item = Item(kind: .text("", size: size), frame: .init(x: p.x, y: p.y - lineHeight / 2, width: boxWidth(placeholder: placeholder), height: lineHeight))
            item.fixedWidth = true
            return item
        }

        /// The band behind `lines`, the text's lines from the top down, each as wide as its words. An empty line has no
        /// band and parts the ones around it.
        public static func band(_ lines: [CGRect]) -> CGPath {
            let path = CGMutablePath()
            for corners in outlines(lines) {
                path.move(to: CGPoint(x: (corners[0].at.x + corners[1].at.x) / 2, y: corners[0].at.y))
                for i in 1...corners.count {
                    let corner = corners[i % corners.count]
                    path.addArc(tangent1End: corner.at, tangent2End: corners[(i + 1) % corners.count].at, radius: corner.radius)
                }
                path.closeSubpath()
            }
            return path
        }

        /// A corner of the band's outline, and how round it is.
        public struct Corner: Equatable, Sendable { public var at: CGPoint; public var radius: CGFloat }

        /// The corners of each outline of the band, from the top left on round to the right.
        public static func outlines(_ lines: [CGRect]) -> [[Corner]] {
            var found: [[Corner]] = [], group: [CGRect] = []
            func close() {
                if !group.isEmpty { found.append(outline(group)) }
                group = []
            }
            for line in lines {
                guard line.width > 0 else { close(); continue }
                var row = line.insetBy(dx: -padding, dy: 0)
                if let above = group.last {
                    // No seam between two lines, and no step too small to see.
                    row = CGRect(x: row.minX, y: above.maxY, width: row.width, height: row.maxY - above.maxY)
                    if abs(row.minX - above.minX) < 1, abs(row.maxX - above.maxX) < 1 { (row.origin.x, row.size.width) = (above.minX, above.width) }
                }
                group.append(row)
            }
            close()
            return found
        }

        /// One outline round `rows`, which touch: down the right sides and up the left ones.
        private static func outline(_ rows: [CGRect]) -> [Corner] {
            var corners = [CGPoint(x: rows[0].minX, y: rows[0].minY), CGPoint(x: rows[0].maxX, y: rows[0].minY)]
            for (row, next) in zip(rows, rows.dropFirst()) where row.maxX != next.maxX {
                corners += [CGPoint(x: row.maxX, y: row.maxY), CGPoint(x: next.maxX, y: row.maxY)]
            }
            let last = rows[rows.count - 1]
            corners += [CGPoint(x: last.maxX, y: last.maxY), CGPoint(x: last.minX, y: last.maxY)]
            for (row, above) in zip(rows.reversed(), rows.reversed().dropFirst()) where row.minX != above.minX {
                corners += [CGPoint(x: row.minX, y: above.maxY), CGPoint(x: above.minX, y: above.maxY)]
            }
            func half(_ a: CGPoint, _ b: CGPoint) -> CGFloat { max(abs(a.x - b.x), abs(a.y - b.y)) / 2 }
            let n = corners.count
            // A short step's two corners share it, which draws the soft S of Arc's.
            return corners.indices.map { i in
                .init(at: corners[i], radius: min(cornerRadius, half(corners[(i + n - 1) % n], corners[i]), half(corners[i], corners[(i + 1) % n])))
            }
        }
    }
}
