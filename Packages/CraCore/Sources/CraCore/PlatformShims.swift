import Foundation

#if !canImport(CoreGraphics)
/// CoreGraphics' CGVector, which Foundation does not provide outside Apple platforms.
public struct CGVector: Equatable, Sendable {
    public var dx: CGFloat
    public var dy: CGFloat
    public init(dx: CGFloat, dy: CGFloat) { self.dx = dx; self.dy = dy }
    public static let zero = CGVector(dx: 0, dy: 0)
}
#endif

extension NSNumber {
    /// Whether the number is a boolean (JSON true/false, a plist <true/>), not a 0 or 1.
    public var craIsBool: Bool {
        #if canImport(Darwin)
        CFGetTypeID(self) == CFBooleanGetTypeID()
        #else
        // swift-corelibs-foundation: booleans are __NSCFBoolean with objCType "c"; integers report "i"/"q", decimals "d".
        String(cString: objCType) == "c"
        #endif
    }

    /// Whether the number holds a floating-point value, as CFNumberIsFloatType says.
    public var craIsFloat: Bool {
        let t = String(cString: objCType)
        return t == "d" || t == "f"
    }
}
