import Foundation

// Foundation APIs CraCore uses that Apple's Foundation has and swift-corelibs-foundation (Windows, Linux) lacks.
// Same names and labels, so the callers compile unchanged; each stands in only where the real one is missing.

#if !canImport(Darwin)

// MARK: NSData compression (.zlib is raw DEFLATE, RFC 1951, as Apple's Compression framework writes it)

extension NSData {
    public enum CompressionAlgorithm: Sendable { case zlib }

    public enum CraCompressionError: Error { case corrupt }

    /// Raw DEFLATE in stored blocks: any inflater reads it back, Apple's included, though it does not shrink.
    public func compressed(using algorithm: CompressionAlgorithm) throws -> NSData {
        let bytes = [UInt8](self as Data)
        var out: [UInt8] = []
        var offset = 0
        repeat {
            let n = Swift.min(65_535, bytes.count - offset)
            let final = offset + n == bytes.count
            out.append(final ? 1 : 0)
            out += [UInt8(n & 0xff), UInt8(n >> 8), UInt8(~n & 0xff), UInt8((~n >> 8) & 0xff)]
            out += bytes[offset..<(offset + n)]
            offset += n
        } while offset < bytes.count
        return Data(out) as NSData
    }

    public func decompressed(using algorithm: CompressionAlgorithm) throws -> NSData {
        var inflater = Inflater(src: [UInt8](self as Data))
        return Data(try inflater.run()) as NSData
    }
}

/// A DEFLATE decoder after zlib's puff.c.
private struct Inflater {
    let src: [UInt8]
    var pos = 0, bitBuf: UInt32 = 0, bitCnt = 0
    var out: [UInt8] = []

    struct Huffman { var count = [Int](repeating: 0, count: 16); var symbol: [Int] = [] }

    static let lbase = [3, 4, 5, 6, 7, 8, 9, 10, 11, 13, 15, 17, 19, 23, 27, 31, 35, 43, 51, 59, 67, 83, 99, 115, 131, 163, 195, 227, 258]
    static let lext = [0, 0, 0, 0, 0, 0, 0, 0, 1, 1, 1, 1, 2, 2, 2, 2, 3, 3, 3, 3, 4, 4, 4, 4, 5, 5, 5, 5, 0]
    static let dbase = [1, 2, 3, 4, 5, 7, 9, 13, 17, 25, 33, 49, 65, 97, 129, 193, 257, 385, 513, 769, 1025, 1537, 2049, 3073,
                        4097, 6145, 8193, 12289, 16385, 24577]
    static let dext = [0, 0, 0, 0, 1, 1, 2, 2, 3, 3, 4, 4, 5, 5, 6, 6, 7, 7, 8, 8, 9, 9, 10, 10, 11, 11, 12, 12, 13, 13]

    init(src: [UInt8]) { self.src = src }

    mutating func bits(_ n: Int) throws -> Int {
        while bitCnt < n {
            guard pos < src.count else { throw NSData.CraCompressionError.corrupt }
            bitBuf |= UInt32(src[pos]) << UInt32(bitCnt)
            pos += 1; bitCnt += 8
        }
        let v = Int(bitBuf & UInt32((1 << n) - 1))
        bitBuf >>= UInt32(n); bitCnt -= n
        return v
    }

    static func build(_ lengths: [Int]) -> Huffman {
        var h = Huffman()
        for l in lengths { h.count[l] += 1 }
        h.count[0] = 0
        var offs = [Int](repeating: 0, count: 16)
        for l in 1..<15 { offs[l + 1] = offs[l] + h.count[l] }
        h.symbol = [Int](repeating: 0, count: lengths.count)
        for (sym, l) in lengths.enumerated() where l != 0 { h.symbol[offs[l]] = sym; offs[l] += 1 }
        return h
    }

    mutating func decode(_ h: Huffman) throws -> Int {
        var code = 0, first = 0, index = 0
        for len in 1...15 {
            code |= try bits(1)
            let count = h.count[len]
            if code - count < first { return h.symbol[index + (code - first)] }
            index += count; first += count; first <<= 1; code <<= 1
        }
        throw NSData.CraCompressionError.corrupt
    }

    mutating func codes(_ lit: Huffman, _ dist: Huffman) throws {
        while true {
            let sym = try decode(lit)
            if sym < 256 { out.append(UInt8(sym)); continue }
            if sym == 256 { return }
            let li = sym - 257
            guard li < 29 else { throw NSData.CraCompressionError.corrupt }
            let len = Self.lbase[li] + (try bits(Self.lext[li]))
            let di = try decode(dist)
            guard di < 30 else { throw NSData.CraCompressionError.corrupt }
            let d = Self.dbase[di] + (try bits(Self.dext[di]))
            guard d <= out.count else { throw NSData.CraCompressionError.corrupt }
            for _ in 0..<len { out.append(out[out.count - d]) }
        }
    }

    mutating func run() throws -> [UInt8] {
        var last = 0
        repeat {
            last = try bits(1)
            switch try bits(2) {
            case 0:
                bitBuf = 0; bitCnt = 0
                guard pos + 4 <= src.count else { throw NSData.CraCompressionError.corrupt }
                let len = Int(src[pos]) | Int(src[pos + 1]) << 8
                let nlen = Int(src[pos + 2]) | Int(src[pos + 3]) << 8
                guard len == ~nlen & 0xffff, pos + 4 + len <= src.count else { throw NSData.CraCompressionError.corrupt }
                out += src[(pos + 4)..<(pos + 4 + len)]
                pos += 4 + len
            case 1:
                var l = [Int](repeating: 8, count: 288)
                for i in 144..<256 { l[i] = 9 }
                for i in 256..<280 { l[i] = 7 }
                try codes(Self.build(l), Self.build([Int](repeating: 5, count: 30)))
            case 2:
                let nlen = try bits(5) + 257, ndist = try bits(5) + 1, ncode = try bits(4) + 4
                let order = [16, 17, 18, 0, 8, 7, 9, 6, 10, 5, 11, 4, 12, 3, 13, 2, 14, 1, 15]
                var cl = [Int](repeating: 0, count: 19)
                for i in 0..<ncode { cl[order[i]] = try bits(3) }
                let lencode = Self.build(cl)
                var lengths: [Int] = []
                while lengths.count < nlen + ndist {
                    let sym = try decode(lencode)
                    switch sym {
                    case 0..<16: lengths.append(sym)
                    case 16:
                        guard let prev = lengths.last else { throw NSData.CraCompressionError.corrupt }
                        lengths += [Int](repeating: prev, count: 3 + (try bits(2)))
                    case 17: lengths += [Int](repeating: 0, count: 3 + (try bits(3)))
                    default: lengths += [Int](repeating: 0, count: 11 + (try bits(7)))
                    }
                }
                guard lengths.count == nlen + ndist else { throw NSData.CraCompressionError.corrupt }
                try codes(Self.build(Array(lengths[0..<nlen])), Self.build(Array(lengths[nlen...])))
            default:
                throw NSData.CraCompressionError.corrupt
            }
        } while last == 0
        return out
    }
}

// MARK: RelativeDateTimeFormatter (English, as Cra words everything)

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
        let c = calendar.dateComponents([.year, .month, .weekOfMonth, .day, .hour, .minute, .second], from: from, to: to)
        let units: [(Int?, String, String?, String?)] = [
            (c.year, "year", "last year", "next year"), (c.month, "month", "last month", "next month"),
            (c.weekOfMonth, "week", "last week", "next week"), (c.day, "day", "yesterday", "tomorrow"),
            (c.hour, "hour", nil, nil), (c.minute, "minute", nil, nil), (c.second, "second", nil, nil),
        ]
        for (value, unit, lastName, nextName) in units {
            guard let value, value > 0 else { continue }
            if dateTimeStyle == .named, value == 1, let name = past ? lastName : nextName { return name }
            let phrase = "\(value) \(unit)\(value == 1 ? "" : "s")"
            return past ? "\(phrase) ago" : "in \(phrase)"
        }
        return dateTimeStyle == .named ? "now" : (past ? "0 seconds ago" : "in 0 seconds")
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
