import Foundation

// Foundation APIs CraCore uses that Apple's Foundation has and swift-corelibs-foundation (Windows, Linux) lacks.
// Same names and labels, so the callers compile unchanged; each stands in only where the real one is missing.

#if !canImport(Darwin)

// MARK: NSData compression (.zlib is raw DEFLATE, RFC 1951, as Apple's Compression framework writes it)

extension NSData {
    public enum CompressionAlgorithm: Sendable { case zlib }

    public enum CraCompressionError: Error { case corrupt }

    /// Raw DEFLATE any inflater reads back, Apple's included. Its bytes are not the ones Apple's compressor picks.
    public func compressed(using algorithm: CompressionAlgorithm) throws -> NSData {
        Data(Deflater.deflate([UInt8](self as Data))) as NSData
    }

    public func decompressed(using algorithm: CompressionAlgorithm) throws -> NSData {
        var inflater = Inflater(src: [UInt8](self as Data))
        return Data(try inflater.run()) as NSData
    }
}

/// A DEFLATE encoder: LZ77 matches over the 32 KB window in blocks with Huffman codes of their own, or stored blocks when
/// those are smaller.
private enum Deflater {
    private struct Bits {
        var out: [UInt8] = [], buf: UInt64 = 0, count = 0
        mutating func put(_ value: Int, _ n: Int) {
            buf |= UInt64(value) << UInt64(count); count += n
            while count >= 8 { out.append(UInt8(truncatingIfNeeded: buf)); buf >>= 8; count -= 8 }
        }
        /// Huffman codes go in with their highest bit first.
        mutating func code(_ value: Int, _ n: Int) {
            var reversed = 0
            for i in 0..<n where value >> i & 1 == 1 { reversed |= 1 << (n - 1 - i) }
            put(reversed, n)
        }
        mutating func finish() { if count > 0 { put(0, 8 - count) } }
    }

    static func deflate(_ src: [UInt8]) -> [UInt8] {
        let packed = dynamic(src)
        let storedSize = src.count + 5 * Swift.max(1, (src.count + 65_534) / 65_535)
        return packed.count < storedSize ? packed : stored(src)
    }

    private static func stored(_ bytes: [UInt8]) -> [UInt8] {
        var out: [UInt8] = []
        var offset = 0
        repeat {
            let n = Swift.min(65_535, bytes.count - offset)
            out.append(offset + n == bytes.count ? 1 : 0)
            out += [UInt8(n & 0xff), UInt8(n >> 8), UInt8(~n & 0xff), UInt8((~n >> 8) & 0xff)]
            out += bytes[offset..<(offset + n)]
            offset += n
        } while offset < bytes.count
        return out
    }

    /// Code lengths of at most `limit` bits for `counts`: Huffman's, with the counts flattened until the tree is shallow enough.
    private static func lengths(_ counts: [Int], limit: Int) -> [Int] {
        var counts = counts
        // A code needs two symbols to be complete.
        for i in counts.indices where counts.lazy.filter({ $0 > 0 }).count < 2 && counts[i] == 0 { counts[i] = 1 }
        while true {
            let leaves = counts.indices.filter { counts[$0] > 0 }.sorted { (counts[$0], $0) < (counts[$1], $1) }
            var weight = leaves.map { counts[$0] }, parent = [Int](repeating: 0, count: 2 * leaves.count - 1)
            var leaf = 0, node = leaves.count
            func smallest() -> Int {
                if leaf < leaves.count, node >= weight.count || weight[leaf] <= weight[node] { leaf += 1; return leaf - 1 }
                node += 1
                return node - 1
            }
            while weight.count < 2 * leaves.count - 1 {
                let a = smallest(), b = smallest()
                parent[a] = weight.count; parent[b] = weight.count
                weight.append(weight[a] + weight[b])
            }
            var depth = [Int](repeating: 0, count: weight.count)
            for i in stride(from: weight.count - 2, through: 0, by: -1) { depth[i] = depth[parent[i]] + 1 }
            if depth.max()! <= limit {
                var out = [Int](repeating: 0, count: counts.count)
                for (i, symbol) in leaves.enumerated() { out[symbol] = depth[i] }
                return out
            }
            counts = counts.map { $0 > 0 ? $0 / 2 + 1 : 0 }
        }
    }

    /// The canonical codes for `lengths` (RFC 1951, 3.2.2).
    private static func codes(_ lengths: [Int]) -> [Int] {
        var next = [Int](repeating: 0, count: 17)
        for l in 1...15 { next[l + 1] = (next[l] + lengths.lazy.filter { $0 == l }.count) << 1 }
        return lengths.map { l in
            guard l > 0 else { return 0 }
            next[l] += 1
            return next[l] - 1
        }
    }

    /// A literal byte (`distance` 0) or a match.
    private struct Token { var value: Int, distance: Int }

    private static func block(_ tokens: ArraySlice<Token>, last: Bool, into bits: inout Bits) {
        func lengthCode(_ n: Int) -> Int { Inflater.lbase.lastIndex { $0 <= n }! }
        func distanceCode(_ n: Int) -> Int { Inflater.dbase.lastIndex { $0 <= n }! }
        var literals = [Int](repeating: 0, count: 286), distances = [Int](repeating: 0, count: 30)
        literals[256] = 1
        for t in tokens {
            if t.distance == 0 { literals[t.value] += 1 } else {
                literals[257 + lengthCode(t.value)] += 1; distances[distanceCode(t.distance)] += 1
            }
        }
        let ll = lengths(literals, limit: 15), dl = lengths(distances, limit: 15)
        let lc = codes(ll), dc = codes(dl)
        // The lengths themselves, each written out but for runs of zeros.
        var runs: [(symbol: Int, extra: Int, bits: Int)] = []
        let all = ll + dl
        var i = 0
        while i < all.count {
            var n = 0
            while i + n < all.count, all[i + n] == 0, n < 138 { n += 1 }
            if n >= 11 { runs.append((18, n - 11, 7)); i += n } else if n >= 3 { runs.append((17, n - 3, 3)); i += n } else {
                runs.append((all[i], 0, 0)); i += 1
            }
        }
        var used = [Int](repeating: 0, count: 19)
        for r in runs { used[r.symbol] += 1 }
        let cl = lengths(used, limit: 7), cc = codes(cl)
        bits.put(last ? 1 : 0, 1); bits.put(2, 2)
        bits.put(286 - 257, 5); bits.put(30 - 1, 5); bits.put(19 - 4, 4)
        for symbol in Inflater.order { bits.put(cl[symbol], 3) }
        for r in runs { bits.code(cc[r.symbol], cl[r.symbol]); bits.put(r.extra, r.bits) }
        for t in tokens {
            if t.distance == 0 { bits.code(lc[t.value], ll[t.value]); continue }
            let l = lengthCode(t.value), d = distanceCode(t.distance)
            bits.code(lc[257 + l], ll[257 + l]); bits.put(t.value - Inflater.lbase[l], Inflater.lext[l])
            bits.code(dc[d], dl[d]); bits.put(t.distance - Inflater.dbase[d], Inflater.dext[d])
        }
        bits.code(lc[256], ll[256])
    }

    private static func dynamic(_ src: [UInt8]) -> [UInt8] {
        let n = src.count, window = 32_768
        var tokens: [Token] = []
        var head = [Int](repeating: -1, count: 1 << 15)
        var prev = [Int](repeating: -1, count: window)
        func hash(_ i: Int) -> Int { ((Int(src[i]) << 10) ^ (Int(src[i + 1]) << 5) ^ Int(src[i + 2])) & 0x7fff }
        func remember(_ i: Int) {
            guard i + 2 < n else { return }
            let h = hash(i)
            prev[i & (window - 1)] = head[h]
            head[h] = i
        }
        var i = 0
        while i < n {
            var length = 0, distance = 0
            if i + 2 < n {
                var at = head[hash(i)], tries = 128
                let limit = Swift.min(258, n - i)
                while at >= 0, i - at <= window, tries > 0 {
                    var l = 0
                    while l < limit, src[at + l] == src[i + l] { l += 1 }
                    if l > length { length = l; distance = i - at; if l == limit { break } }
                    let next = prev[at & (window - 1)]
                    guard next < at else { break }
                    at = next; tries -= 1
                }
            }
            // Three bytes from far back cost more bits than the bytes themselves.
            if length > 3 || (length == 3 && distance <= 4_096) {
                tokens.append(Token(value: length, distance: distance))
                for k in i..<(i + length) { remember(k) }
                i += length
            } else {
                tokens.append(Token(value: Int(src[i]), distance: 0)); remember(i); i += 1
            }
        }
        var bits = Bits(), start = 0
        repeat {
            let end = Swift.min(tokens.count, start + 32_768)
            block(tokens[start..<end], last: end == tokens.count, into: &bits)
            start = end
        } while start < tokens.count
        bits.finish()
        return bits.out
    }
}

/// A DEFLATE decoder after zlib's puff.c.
private struct Inflater {
    let src: [UInt8]
    var pos = 0, bitBuf: UInt32 = 0, bitCnt = 0
    var out: [UInt8] = []

    struct Huffman { var count = [Int](repeating: 0, count: 16); var symbol: [Int] = [] }

    static let order = [16, 17, 18, 0, 8, 7, 9, 6, 10, 5, 11, 4, 12, 3, 13, 2, 14, 1, 15]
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
                var cl = [Int](repeating: 0, count: 19)
                for i in 0..<ncode { cl[Self.order[i]] = try bits(3) }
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
        let c = calendar.dateComponents([.year, .month, .weekOfMonth, .day, .hour, .minute, .second], from: from, to: to)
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
