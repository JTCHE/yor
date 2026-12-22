import Foundation

/// What an agent's order or answer is written with. Foundation off the Mac writes no CGFloat, which a point's x and y are: it throws.
public enum MCPJSON {
    public static func data(withJSONObject object: Any, options: JSONSerialization.WritingOptions = []) throws -> Data {
        #if canImport(Darwin)
        try JSONSerialization.data(withJSONObject: object, options: options)
        #else
        try JSONSerialization.data(withJSONObject: plain(object), options: options)
        #endif
    }

    static func plain(_ value: Any) -> Any {
        switch value {
        case let number as CGFloat: Double(number)
        case let list as [Any]: list.map(plain)
        case let object as [String: Any]: object.mapValues(plain)
        default: value
        }
    }
}
