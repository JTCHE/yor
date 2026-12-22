#if !canImport(CoreGraphics)
@testable import CraCore

/// CoreGraphics' own, for the Mac's tests that count a path's elements.
extension CGPath {
    func applyWithBlock(_ block: (CGPathElementKind) -> Void) { elements.forEach(block) }
}
#endif
