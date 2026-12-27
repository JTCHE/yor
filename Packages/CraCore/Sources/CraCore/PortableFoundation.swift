import Foundation

// Foundation APIs CraCore uses that Apple's Foundation has and swift-corelibs-foundation (Windows, Linux) lacks.
// Same names and labels, so the callers compile unchanged; each stands in only where the real one is missing.

#if !canImport(Darwin)
import Compression

// MARK: NSData compression (.zlib is raw DEFLATE, RFC 1951, as Apple's Compression framework writes it)

extension NSData {
    public enum CompressionAlgorithm: Sendable { case zlib }

    public enum CraCompressionError: Error { case corrupt }

    /// Raw DEFLATE any inflater reads back, Apple's included. Its bytes are not the ones Apple's compressor picks.
    public func compressed(using algorithm: CompressionAlgorithm) throws -> NSData {
        Data(RawDeflate.packed([UInt8](self as Data))) as NSData
    }

    public func decompressed(using algorithm: CompressionAlgorithm) throws -> NSData {
        guard let bytes = RawDeflate.unpacked([UInt8](self as Data)) else { throw CraCompressionError.corrupt }
        return Data(bytes) as NSData
    }
}

// MARK: RelativeDateTimeFormatter (in Cra's language)

public final class RelativeDateTimeFormatter {
    public enum UnitsStyle: Sendable { case full, spellOut, short, abbreviated }
    public enum DateTimeStyle: Sendable { case numeric, named }

    public var locale: Locale = Locale(identifier: "en_US")
    public var unitsStyle: UnitsStyle = .full
    public var dateTimeStyle: DateTimeStyle = .numeric
    public var calendar = Calendar(identifier: .gregorian)

    public init() {}

    public func localizedString(fromTimeInterval interval: TimeInterval) -> String {
        let now = Date()
        return localizedString(for: now.addingTimeInterval(interval), relativeTo: now)
    }

    public func localizedString(for date: Date, relativeTo reference: Date) -> String {
        let past = date < reference
        let (from, to) = past ? (date, reference) : (reference, date)
        return words(calendar.dateComponents([.year, .month, .weekOfMonth, .day, .hour, .minute, .second], from: from, to: to), past: past)
    }

    /// The largest unit `components` has; a negative one is in the past.
    public func localizedString(from components: DateComponents) -> String {
        var size = components
        var past = false
        for unit in [Calendar.Component.year, .month, .weekOfMonth, .day, .hour, .minute, .second] {
            guard let value = components.value(for: unit), value != 0 else { continue }
            if value < 0 { past = true }
            size.setValue(abs(value), for: unit)
        }
        return words(size, past: past)
    }

    private func words(_ c: DateComponents, past: Bool) -> String {
        let units: [(Int?, String, String?)] = [
            (c.year, "year", "next year"), (c.month, "month", "next month"),
            (c.weekOfMonth, "week", "next week"), (c.day, "day", "tomorrow"),
            (c.hour, "hour", nil), (c.minute, "minute", nil), (c.second, "second", nil),
        ]
        for (value, unit, nextName) in units {
            guard let value, value > 0 else { continue }
            if past, let age = DesktopLanguage.Age(rawValue: unit) {
                if dateTimeStyle == .named, value == 1, let name = DesktopLanguage.last(age) { return name }
                return DesktopLanguage.ago(value, age)
            }
            if dateTimeStyle == .named, value == 1, let nextName { return nextName }
            let phrase = "\(value) \(unit)\(value == 1 ? "" : "s")"
            return "in \(phrase)"
        }
        return dateTimeStyle == .named ? "now" : (past ? DesktopLanguage.ago(0, .second) : "in 0 seconds")
    }
}

// MARK: Bundle.preferredLocalizations, which swift-corelibs-foundation doesn't match by region or script

enum LocalizationMatch {
    /// The first wanted language `available` has, as macOS matches it: exactly, else by script or region, else by language.
    static func best(available: [String], preferred: [String]) -> String? {
        for wanted in preferred {
            let parts = wanted.replacingOccurrences(of: "_", with: "-").split(separator: "-").map(String.init)
            guard let language = parts.first?.lowercased() else { continue }
            let script = parts.dropFirst().first { $0.count == 4 }
            let region = parts.dropFirst().first { $0.count == 2 || $0.count == 3 }?.uppercased()
            var tries = [wanted]
            if let region { tries.append("\(language)-\(region)") }
            switch language {
            case "zh":
                let traditional = script.map { $0 == "Hant" } ?? ["TW", "HK", "MO"].contains(region ?? "")
                tries += traditional ? ["zh-TW", "zh-Hant"] : ["zh-CN", "zh-Hans"]
            case "en": tries += region == nil || region == "US" ? ["en", "en-US"] : ["en-GB"]
            case "es": if let region, region != "ES" { tries.append("es-419") }
            case "pt": tries += region == nil || region == "BR" ? ["pt-BR"] : ["pt-PT"]
            case "no": tries.append("nb")
            default: break
            }
            tries.append(language)
            for name in tries {
                if let found = available.first(where: { $0.caseInsensitiveCompare(name) == .orderedSame }) { return found }
            }
        }
        return available.first { $0 == "en" } ?? available.first { $0 == "en-US" } ?? available.first
    }
}

// MARK: Links in text, where NSDataDetector is missing

enum LinkScanner {
    /// http(s) addresses in `text`, as a link detector finds them, trailing punctuation dropped.
    static func urls(in text: String) -> [URL] {
        guard let re = try? NSRegularExpression(pattern: "https?://[^\\s<>\"']+", options: [.caseInsensitive]) else { return [] }
        return re.matches(in: text, range: NSRange(text.startIndex..., in: text)).compactMap { m in
            guard let r = Range(m.range, in: text) else { return nil }
            var s = String(text[r])
            while let last = s.last, ".,;:!?)]}".contains(last) { s.removeLast() }
            return URL(string: s)
        }
    }
}

#endif

// MARK: IP addresses, parsed the way inet_aton and inet_pton read them

enum IPAddressParse {
    /// inet_aton: 1 to 4 parts in decimal, octal (0…) or hex (0x…), the last one filling the remaining bytes.
    static func ipv4Lenient(_ s: String) -> UInt32? {
        let parts = s.split(separator: ".", omittingEmptySubsequences: false)
        guard (1...4).contains(parts.count) else { return nil }
        var values: [UInt64] = []
        for p in parts {
            var t = Substring(p), radix = 10
            if t.lowercased().hasPrefix("0x") { t = t.dropFirst(2); radix = 16 } else if t.count > 1, t.hasPrefix("0") { t = t.dropFirst(); radix = 8 }
            guard !t.isEmpty, let v = UInt64(t, radix: radix) else { return nil }
            values.append(v)
        }
        let limits: [UInt64] = [0xffff_ffff, 0xff_ffff, 0xffff, 0xff]
        let last = values.removeLast()
        guard values.allSatisfy({ $0 <= 0xff }), last <= limits[values.count] else { return nil }
        var result: UInt64 = 0
        for (i, v) in values.enumerated() { result |= v << UInt64(8 * (3 - i)) }
        return UInt32(result | last)
    }

    /// inet_pton(AF_INET): exactly four decimal parts of 0 to 255. Host byte order.
    static func ipv4Strict(_ s: String) -> UInt32? {
        let parts = s.split(separator: ".", omittingEmptySubsequences: false)
        guard parts.count == 4 else { return nil }
        var result: UInt32 = 0
        for p in parts {
            guard !p.isEmpty, p.count <= 3, p.allSatisfy(\.isASCII), let v = UInt32(p), v <= 255 else { return nil }
            result = result << 8 | v
        }
        return result
    }

    /// inet_pton(AF_INET6): eight groups, one "::" for a run of zeros, an IPv4 tail allowed. Network byte order.
    static func ipv6(_ s: String) -> [UInt8]? {
        let halves = s.components(separatedBy: "::")
        guard halves.count <= 2 else { return nil }
        func groups(_ part: String) -> [UInt16]? {
            if part.isEmpty { return [] }
            var out: [UInt16] = []
            let items = part.split(separator: ":", omittingEmptySubsequences: false)
            for (i, item) in items.enumerated() {
                if i == items.count - 1, item.contains(".") {
                    guard let v4 = ipv4Strict(String(item)) else { return nil }
                    out += [UInt16(v4 >> 16), UInt16(v4 & 0xffff)]
                } else {
                    guard (1...4).contains(item.count), let g = UInt16(item, radix: 16) else { return nil }
                    out.append(g)
                }
            }
            return out
        }
        guard let head = groups(halves[0]) else { return nil }
        var all: [UInt16]
        if halves.count == 2 {
            guard let tail = groups(halves[1]), head.count + tail.count < 8 else { return nil }
            all = head + [UInt16](repeating: 0, count: 8 - head.count - tail.count) + tail
        } else {
            guard head.count == 8 else { return nil }
            all = head
        }
        return all.flatMap { [UInt8($0 >> 8), UInt8($0 & 0xff)] }
    }
}

#if !canImport(Darwin)
/// Without other processes to coordinate with (the iPhone's share extension), the accessor runs on the file itself.
public final class NSFileCoordinator {
    public struct WritingOptions: OptionSet, Sendable {
        public let rawValue: UInt
        public init(rawValue: UInt) { self.rawValue = rawValue }
    }
    public init(filePresenter: Any? = nil) {}
    public func coordinate(writingItemAt url: URL, options: WritingOptions = [], error: UnsafeMutablePointer<NSError?>?,
                           byAccessor writer: (URL) -> Void) {
        writer(url)
    }
}
#endif

#if !canImport(Darwin) && canImport(FoundationNetworking)
import FoundationNetworking
extension HTTPCookiePropertyKey {
    /// Apple's key for a cookie's SameSite attribute, missing from swift-corelibs-foundation.
    public static let sameSitePolicy = HTTPCookiePropertyKey("SameSite")
}
#endif

#if !canImport(Darwin)
/// No Objective-C autorelease pools outside Apple platforms: the body just runs.
public func autoreleasepool<Result>(invoking body: () throws -> Result) rethrows -> Result { try body() }
#endif
