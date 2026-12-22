import Foundation

#if !canImport(CoreGraphics)
// swift-corelibs-foundation's CGRect counts rectangles that only share an edge as intersecting, and its contains(_:)
// compares a rebuilt union, which rounding breaks. These read as CoreGraphics does. Internal, so they win over
// Foundation's inside this module and never clash in one that imports both.
extension CGRect {
    func intersects(_ other: CGRect) -> Bool {
        guard !isNull, !other.isNull else { return false }
        return minX < other.maxX && other.minX < maxX && minY < other.maxY && other.minY < maxY
    }

    func contains(_ other: CGRect) -> Bool {
        guard !isNull, !other.isNull else { return false }
        return minX <= other.minX && maxX >= other.maxX && minY <= other.minY && maxY >= other.maxY
    }
}
#endif
