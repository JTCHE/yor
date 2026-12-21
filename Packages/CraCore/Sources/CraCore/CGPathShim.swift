import Foundation

#if !canImport(CoreGraphics)
// The part of CoreGraphics' CGAffineTransform and CGPath that CraCore uses, for platforms without CoreGraphics
// (Windows, Linux). Same names and argument labels, so the code that builds paths compiles unchanged. Arcs and
// ellipses become cubic Béziers, as CoreGraphics stores them.

public struct CGAffineTransform: Equatable, Sendable {
    public var a, b, c, d, tx, ty: CGFloat
    public init(a: CGFloat, b: CGFloat, c: CGFloat, d: CGFloat, tx: CGFloat, ty: CGFloat) {
        self.a = a; self.b = b; self.c = c; self.d = d; self.tx = tx; self.ty = ty
    }
    public init() { self.init(a: 1, b: 0, c: 0, d: 1, tx: 0, ty: 0) }
    public static let identity = CGAffineTransform()
    public init(translationX x: CGFloat, y: CGFloat) { self.init(a: 1, b: 0, c: 0, d: 1, tx: x, ty: y) }
    public init(scaleX x: CGFloat, y: CGFloat) { self.init(a: x, b: 0, c: 0, d: y, tx: 0, ty: 0) }
    public init(rotationAngle angle: CGFloat) {
        let cs = CGFloat(cos(Double(angle))), sn = CGFloat(sin(Double(angle)))
        self.init(a: cs, b: sn, c: -sn, d: cs, tx: 0, ty: 0)
    }
    public var isIdentity: Bool { self == .identity }
    /// `self` then `t`, as CoreGraphics composes them.
    public func concatenating(_ t: CGAffineTransform) -> CGAffineTransform {
        CGAffineTransform(a: a * t.a + b * t.c, b: a * t.b + b * t.d,
                          c: c * t.a + d * t.c, d: c * t.b + d * t.d,
                          tx: tx * t.a + ty * t.c + t.tx, ty: tx * t.b + ty * t.d + t.ty)
    }
    public func translatedBy(x: CGFloat, y: CGFloat) -> CGAffineTransform { CGAffineTransform(translationX: x, y: y).concatenating(self) }
    public func scaledBy(x: CGFloat, y: CGFloat) -> CGAffineTransform { CGAffineTransform(scaleX: x, y: y).concatenating(self) }
    public func rotated(by angle: CGFloat) -> CGAffineTransform { CGAffineTransform(rotationAngle: angle).concatenating(self) }
    public func inverted() -> CGAffineTransform {
        let det = a * d - b * c
        guard det != 0 else { return self }
        return CGAffineTransform(a: d / det, b: -b / det, c: -c / det, d: a / det,
                                 tx: (c * ty - d * tx) / det, ty: (b * tx - a * ty) / det)
    }
}

extension CGPoint {
    public func applying(_ t: CGAffineTransform) -> CGPoint {
        CGPoint(x: t.a * x + t.c * y + t.tx, y: t.b * x + t.d * y + t.ty)
    }
}

extension CGSize {
    public func applying(_ t: CGAffineTransform) -> CGSize {
        CGSize(width: t.a * width + t.c * height, height: t.b * width + t.d * height)
    }
}

extension CGRect {
    public func applying(_ t: CGAffineTransform) -> CGRect {
        let corners = [CGPoint(x: minX, y: minY), CGPoint(x: maxX, y: minY), CGPoint(x: minX, y: maxY), CGPoint(x: maxX, y: maxY)]
            .map { $0.applying(t) }
        let xs = corners.map(\.x), ys = corners.map(\.y)
        return CGRect(x: xs.min()!, y: ys.min()!, width: xs.max()! - xs.min()!, height: ys.max()! - ys.min()!)
    }
}

public enum CGPathElementKind: Equatable, Sendable {
    case move(CGPoint)
    case line(CGPoint)
    case quad(CGPoint, CGPoint)
    case curve(CGPoint, CGPoint, CGPoint)
    case close
}

public class CGPath: Equatable, @unchecked Sendable {
    public internal(set) var elements: [CGPathElementKind] = []

    init(elements: [CGPathElementKind] = []) { self.elements = elements }

    public convenience init(rect: CGRect, transform: UnsafePointer<CGAffineTransform>?) {
        let p = CGMutablePath(); p.addRect(rect, transform: transform?.pointee ?? .identity)
        self.init(elements: p.elements)
    }
    public convenience init(roundedRect rect: CGRect, cornerWidth: CGFloat, cornerHeight: CGFloat, transform: UnsafePointer<CGAffineTransform>?) {
        let p = CGMutablePath()
        p.addRoundedRect(in: rect, cornerWidth: cornerWidth, cornerHeight: cornerHeight, transform: transform?.pointee ?? .identity)
        self.init(elements: p.elements)
    }
    public convenience init(ellipseIn rect: CGRect, transform: UnsafePointer<CGAffineTransform>?) {
        let p = CGMutablePath(); p.addEllipse(in: rect, transform: transform?.pointee ?? .identity)
        self.init(elements: p.elements)
    }

    public static func == (l: CGPath, r: CGPath) -> Bool { l.elements == r.elements }

    public var isEmpty: Bool { elements.isEmpty }

    public var currentPoint: CGPoint {
        var start = CGPoint.zero, current = CGPoint.zero
        for e in elements {
            switch e {
            case .move(let p): start = p; current = p
            case .line(let p), .quad(_, let p), .curve(_, _, let p): current = p
            case .close: current = start
            }
        }
        return current
    }

    /// Every point including control points, as CGPath.boundingBox.
    public var boundingBox: CGRect {
        var pts: [CGPoint] = []
        for e in elements {
            switch e {
            case .move(let p), .line(let p): pts.append(p)
            case .quad(let c, let p): pts += [c, p]
            case .curve(let c1, let c2, let p): pts += [c1, c2, p]
            case .close: break
            }
        }
        return Self.box(pts)
    }

    /// The path's own extent, curves measured where they run rather than by their control points.
    public var boundingBoxOfPath: CGRect {
        var pts: [CGPoint] = []
        var current = CGPoint.zero, start = CGPoint.zero
        for e in elements {
            switch e {
            case .move(let p): pts.append(p); current = p; start = p
            case .line(let p): pts.append(p); current = p
            case .quad(let c, let p):
                let c1 = CGPoint(x: current.x + 2 / 3 * (c.x - current.x), y: current.y + 2 / 3 * (c.y - current.y))
                let c2 = CGPoint(x: p.x + 2 / 3 * (c.x - p.x), y: p.y + 2 / 3 * (c.y - p.y))
                pts += Self.cubicExtrema(current, c1, c2, p); current = p
            case .curve(let c1, let c2, let p): pts += Self.cubicExtrema(current, c1, c2, p); current = p
            case .close: current = start
            }
        }
        return Self.box(pts)
    }

    public func copy() -> CGPath? { CGPath(elements: elements) }
    public func mutableCopy() -> CGMutablePath? { CGMutablePath(elements: elements) }
    public func copy(using transform: UnsafeMutablePointer<CGAffineTransform>?) -> CGPath? {
        guard let t = transform?.pointee else { return copy() }
        return CGPath(elements: elements.map { Self.apply(t, $0) })
    }

    static func apply(_ t: CGAffineTransform, _ e: CGPathElementKind) -> CGPathElementKind {
        switch e {
        case .move(let p): return .move(p.applying(t))
        case .line(let p): return .line(p.applying(t))
        case .quad(let c, let p): return .quad(c.applying(t), p.applying(t))
        case .curve(let c1, let c2, let p): return .curve(c1.applying(t), c2.applying(t), p.applying(t))
        case .close: return .close
        }
    }

    static func box(_ pts: [CGPoint]) -> CGRect {
        guard let first = pts.first else { return .null }
        var minX = first.x, minY = first.y, maxX = first.x, maxY = first.y
        for p in pts { minX = min(minX, p.x); minY = min(minY, p.y); maxX = max(maxX, p.x); maxY = max(maxY, p.y) }
        return CGRect(x: minX, y: minY, width: maxX - minX, height: maxY - minY)
    }

    /// The end points of a cubic and the points where it turns in x or y.
    static func cubicExtrema(_ p0: CGPoint, _ p1: CGPoint, _ p2: CGPoint, _ p3: CGPoint) -> [CGPoint] {
        func at(_ t: Double) -> CGPoint {
            let mt = 1 - t
            let x = mt * mt * mt * Double(p0.x) + 3 * mt * mt * t * Double(p1.x) + 3 * mt * t * t * Double(p2.x) + t * t * t * Double(p3.x)
            let y = mt * mt * mt * Double(p0.y) + 3 * mt * mt * t * Double(p1.y) + 3 * mt * t * t * Double(p2.y) + t * t * t * Double(p3.y)
            return CGPoint(x: x, y: y)
        }
        func roots(_ a0: Double, _ a1: Double, _ a2: Double, _ a3: Double) -> [Double] {
            // Derivative of the cubic Bézier in one coordinate: a t² + b t + c.
            let a = 3 * (-a0 + 3 * a1 - 3 * a2 + a3), b = 6 * (a0 - 2 * a1 + a2), c = 3 * (a1 - a0)
            if abs(a) < 1e-12 { return abs(b) < 1e-12 ? [] : [-c / b] }
            let disc = b * b - 4 * a * c
            guard disc >= 0 else { return [] }
            let s = disc.squareRoot()
            return [(-b + s) / (2 * a), (-b - s) / (2 * a)]
        }
        let ts = roots(Double(p0.x), Double(p1.x), Double(p2.x), Double(p3.x)) + roots(Double(p0.y), Double(p1.y), Double(p2.y), Double(p3.y))
        return [p0, p3] + ts.filter { $0 > 0 && $0 < 1 }.map(at)
    }
}

public final class CGMutablePath: CGPath, @unchecked Sendable {
    public override init(elements: [CGPathElementKind] = []) { super.init(elements: elements) }
    public convenience init() { self.init(elements: []) }

    private var hasCurrentPoint: Bool { !elements.isEmpty }

    public func move(to p: CGPoint, transform: CGAffineTransform = .identity) { elements.append(.move(p.applying(transform))) }
    public func addLine(to p: CGPoint, transform: CGAffineTransform = .identity) {
        if !hasCurrentPoint { move(to: p, transform: transform); return }
        elements.append(.line(p.applying(transform)))
    }
    public func addLines(between points: [CGPoint], transform: CGAffineTransform = .identity) {
        guard let first = points.first else { return }
        move(to: first, transform: transform)
        for p in points.dropFirst() { addLine(to: p, transform: transform) }
    }
    public func addQuadCurve(to p: CGPoint, control: CGPoint, transform: CGAffineTransform = .identity) {
        elements.append(.quad(control.applying(transform), p.applying(transform)))
    }
    public func addCurve(to p: CGPoint, control1: CGPoint, control2: CGPoint, transform: CGAffineTransform = .identity) {
        elements.append(.curve(control1.applying(transform), control2.applying(transform), p.applying(transform)))
    }
    public func closeSubpath() { if hasCurrentPoint { elements.append(.close) } }

    public func addRect(_ r: CGRect, transform: CGAffineTransform = .identity) {
        move(to: CGPoint(x: r.minX, y: r.minY), transform: transform)
        addLine(to: CGPoint(x: r.maxX, y: r.minY), transform: transform)
        addLine(to: CGPoint(x: r.maxX, y: r.maxY), transform: transform)
        addLine(to: CGPoint(x: r.minX, y: r.maxY), transform: transform)
        closeSubpath()
    }

    public func addEllipse(in r: CGRect, transform: CGAffineTransform = .identity) {
        let k: CGFloat = 0.5522847498307936
        let cx = r.midX, cy = r.midY, rx = r.width / 2, ry = r.height / 2
        move(to: CGPoint(x: cx + rx, y: cy), transform: transform)
        addCurve(to: CGPoint(x: cx, y: cy + ry), control1: CGPoint(x: cx + rx, y: cy + k * ry), control2: CGPoint(x: cx + k * rx, y: cy + ry), transform: transform)
        addCurve(to: CGPoint(x: cx - rx, y: cy), control1: CGPoint(x: cx - k * rx, y: cy + ry), control2: CGPoint(x: cx - rx, y: cy + k * ry), transform: transform)
        addCurve(to: CGPoint(x: cx, y: cy - ry), control1: CGPoint(x: cx - rx, y: cy - k * ry), control2: CGPoint(x: cx - k * rx, y: cy - ry), transform: transform)
        addCurve(to: CGPoint(x: cx + rx, y: cy), control1: CGPoint(x: cx + k * rx, y: cy - ry), control2: CGPoint(x: cx + rx, y: cy - k * ry), transform: transform)
        closeSubpath()
    }

    public func addRoundedRect(in r: CGRect, cornerWidth: CGFloat, cornerHeight: CGFloat, transform: CGAffineTransform = .identity) {
        let w = min(cornerWidth, r.width / 2), h = min(cornerHeight, r.height / 2)
        guard w > 0, h > 0 else { addRect(r, transform: transform); return }
        let k: CGFloat = 0.5522847498307936
        move(to: CGPoint(x: r.maxX, y: r.midY), transform: transform)
        addLine(to: CGPoint(x: r.maxX, y: r.maxY - h), transform: transform)
        addCurve(to: CGPoint(x: r.maxX - w, y: r.maxY), control1: CGPoint(x: r.maxX, y: r.maxY - h + k * h), control2: CGPoint(x: r.maxX - w + k * w, y: r.maxY), transform: transform)
        addLine(to: CGPoint(x: r.minX + w, y: r.maxY), transform: transform)
        addCurve(to: CGPoint(x: r.minX, y: r.maxY - h), control1: CGPoint(x: r.minX + w - k * w, y: r.maxY), control2: CGPoint(x: r.minX, y: r.maxY - h + k * h), transform: transform)
        addLine(to: CGPoint(x: r.minX, y: r.minY + h), transform: transform)
        addCurve(to: CGPoint(x: r.minX + w, y: r.minY), control1: CGPoint(x: r.minX, y: r.minY + h - k * h), control2: CGPoint(x: r.minX + w - k * w, y: r.minY), transform: transform)
        addLine(to: CGPoint(x: r.maxX - w, y: r.minY), transform: transform)
        addCurve(to: CGPoint(x: r.maxX, y: r.minY + h), control1: CGPoint(x: r.maxX - w + k * w, y: r.minY), control2: CGPoint(x: r.maxX, y: r.minY + h - k * h), transform: transform)
        closeSubpath()
    }

    public func addPath(_ path: CGPath, transform: CGAffineTransform = .identity) {
        elements += path.elements.map { CGPath.apply(transform, $0) }
    }

    /// An arc of `radius` around `center`, joined to the current point by a line, as CGContext/CGPath addArc.
    public func addArc(center: CGPoint, radius: CGFloat, startAngle: CGFloat, endAngle: CGFloat, clockwise: Bool,
                       transform: CGAffineTransform = .identity) {
        // CoreGraphics' angles: counterclockwise is the positive direction in a y-up space; `clockwise` reverses it.
        var sweep = Double(endAngle - startAngle)
        if clockwise { if sweep > 0 { sweep -= 2 * .pi * (sweep / (2 * .pi)).rounded(.up) } }
        else { if sweep < 0 { sweep += 2 * .pi * (-sweep / (2 * .pi)).rounded(.up) } }
        let startPoint = CGPoint(x: center.x + radius * CGFloat(cos(Double(startAngle))), y: center.y + radius * CGFloat(sin(Double(startAngle))))
        if hasCurrentPoint { addLine(to: startPoint, transform: transform) } else { move(to: startPoint, transform: transform) }
        appendArc(center: center, radius: Double(radius), from: Double(startAngle), sweep: sweep, transform: transform)
    }

    /// CGPath's tangent arc: a line from the current point towards `tangent1End`, then the arc of `radius` that touches
    /// both the line (current point → tangent1End) and the line (tangent1End → tangent2End).
    public func addArc(tangent1End p1: CGPoint, tangent2End p2: CGPoint, radius: CGFloat, transform: CGAffineTransform = .identity) {
        guard hasCurrentPoint else { move(to: p1, transform: transform); return }
        let p0 = untransformedCurrentPoint(transform)
        let v1 = (x: Double(p0.x - p1.x), y: Double(p0.y - p1.y)), v2 = (x: Double(p2.x - p1.x), y: Double(p2.y - p1.y))
        let l1 = (v1.x * v1.x + v1.y * v1.y).squareRoot(), l2 = (v2.x * v2.x + v2.y * v2.y).squareRoot()
        let r = Double(radius)
        guard l1 > 0, l2 > 0, r > 0 else { addLine(to: p1, transform: transform); return }
        let u1 = (x: v1.x / l1, y: v1.y / l1), u2 = (x: v2.x / l2, y: v2.y / l2)
        let cosA = max(-1, min(1, u1.x * u2.x + u1.y * u2.y))
        let angle = acos(cosA)
        guard angle > 1e-9, abs(angle - .pi) > 1e-9 else { addLine(to: p1, transform: transform); return }
        let dist = r / tan(angle / 2)
        let t1 = CGPoint(x: Double(p1.x) + u1.x * dist, y: Double(p1.y) + u1.y * dist)
        let t2 = CGPoint(x: Double(p1.x) + u2.x * dist, y: Double(p1.y) + u2.y * dist)
        let bis = (x: u1.x + u2.x, y: u1.y + u2.y), bl = (bis.x * bis.x + bis.y * bis.y).squareRoot()
        let cd = r / sin(angle / 2)
        let center = CGPoint(x: Double(p1.x) + bis.x / bl * cd, y: Double(p1.y) + bis.y / bl * cd)
        let a0 = atan2(Double(t1.y - center.y), Double(t1.x - center.x))
        let a1 = atan2(Double(t2.y - center.y), Double(t2.x - center.x))
        var sweep = a1 - a0
        while sweep > .pi { sweep -= 2 * .pi }
        while sweep < -.pi { sweep += 2 * .pi }
        addLine(to: t1, transform: transform)
        appendArc(center: center, radius: r, from: a0, sweep: sweep, transform: transform)
    }

    private func untransformedCurrentPoint(_ transform: CGAffineTransform) -> CGPoint {
        transform.isIdentity ? currentPoint : currentPoint.applying(transform.inverted())
    }

    private func appendArc(center: CGPoint, radius r: Double, from start: Double, sweep: Double, transform: CGAffineTransform) {
        let pieces = max(1, Int((abs(sweep) / (.pi / 2)).rounded(.up)))
        let step = sweep / Double(pieces)
        let k = 4.0 / 3.0 * tan(step / 4)
        var a = start
        for _ in 0..<pieces {
            let b = a + step
            let cx = Double(center.x), cy = Double(center.y)
            let c1 = CGPoint(x: cx + r * (cos(a) - k * sin(a)), y: cy + r * (sin(a) + k * cos(a)))
            let c2 = CGPoint(x: cx + r * (cos(b) + k * sin(b)), y: cy + r * (sin(b) - k * cos(b)))
            let end = CGPoint(x: cx + r * cos(b), y: cy + r * sin(b))
            addCurve(to: end, control1: c1, control2: c2, transform: transform)
            a = b
        }
    }
}
#endif

#if !canImport(CoreGraphics)
extension CGPath {
    /// Stand-in for macOS 14's path subtraction: both outlines in one path, which an even-odd fill shows as `self`
    /// with `other` cut out when `other` lies inside it (the Library icons' cutouts). Not a general boolean
    /// operation: a port would use a polygon clipping library (Clipper2) here.
    public func subtracting(_ other: CGPath, using rule: CGPathFillRule = .winding) -> CGPath {
        CGPath(elements: elements + other.elements)
    }

    /// Stand-in for macOS 14.s path union: both outlines in one path, right for a nonzero fill of shapes that do not overlap.
    public func union(_ other: CGPath, using rule: CGPathFillRule = .winding) -> CGPath {
        CGPath(elements: elements + other.elements)
    }
}
#endif

#if !canImport(CoreGraphics)
public enum CGPathFillRule: Int, Sendable { case winding, evenOdd }

extension CGPath {
    /// Whether `point` is inside the path when filled with `rule`, curves flattened to short segments.
    public func contains(_ point: CGPoint, using rule: CGPathFillRule = .winding, transform: CGAffineTransform = .identity) -> Bool {
        let p = transform.isIdentity ? point : point.applying(transform.inverted())
        var winding = 0, crossings = 0
        func edge(_ a: CGPoint, _ b: CGPoint) {
            guard (a.y <= p.y) != (b.y <= p.y) else { return }
            let x = a.x + (p.y - a.y) / (b.y - a.y) * (b.x - a.x)
            guard x > p.x else { return }
            crossings += 1
            winding += b.y > a.y ? 1 : -1
        }
        var start = CGPoint.zero, current = CGPoint.zero, open = false
        func close() { if open { edge(current, start) }; open = false }
        for e in elements {
            switch e {
            case .move(let q): close(); start = q; current = q; open = true
            case .line(let q): edge(current, q); current = q
            case .quad(let c, let q):
                var prev = current
                for i in 1...16 {
                    let t = CGFloat(i) / 16, mt = 1 - t
                    let pt = CGPoint(x: mt * mt * current.x + 2 * mt * t * c.x + t * t * q.x,
                                     y: mt * mt * current.y + 2 * mt * t * c.y + t * t * q.y)
                    edge(prev, pt); prev = pt
                }
                current = q
            case .curve(let c1, let c2, let q):
                var prev = current
                for i in 1...24 {
                    let t = CGFloat(i) / 24, mt = 1 - t
                    let a = mt * mt * mt, b = 3 * mt * mt * t, c = 3 * mt * t * t, d = t * t * t
                    let pt = CGPoint(x: a * current.x + b * c1.x + c * c2.x + d * q.x,
                                     y: a * current.y + b * c1.y + c * c2.y + d * q.y)
                    edge(prev, pt); prev = pt
                }
                current = q
            case .close: edge(current, start); current = start; open = false
            }
        }
        close()
        return rule == .evenOdd ? crossings % 2 == 1 : winding != 0
    }
}
#endif
