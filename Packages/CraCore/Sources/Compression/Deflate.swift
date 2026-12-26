/// Raw DEFLATE (RFC 1951), as Apple's COMPRESSION_ZLIB reads and writes it, for CraCore's NSData.compressed and the streams
/// of Stream.swift.
public enum RawDeflate {
    public static func packed(_ bytes: [UInt8]) -> [UInt8] { Deflater.deflate(bytes) }

    /// Nil for what isn't DEFLATE, or is cut short.
    public static func unpacked(_ bytes: [UInt8]) -> [UInt8]? {
        var inflater = Inflater(src: bytes)
        do { try inflater.read(until: .max) } catch { return nil }
        return inflater.out
    }
}

/// A DEFLATE encoder: LZ77 matches over the 32 KB window in blocks with Huffman codes of their own, or stored blocks when
/// those are smaller.
enum Deflater {
    struct Bits {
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
        var encoder = Encoder()
        encoder.write(src, last: true)
        return encoder.bits.out
    }

    /// Bytes given in pieces, as one stream: a piece's matches reach back into the 32 KB before it, and a block is written
    /// when it is full, so many small pieces pack as well as one large one.
    struct Encoder {
        private(set) var bits = Bits()
        /// The window, then the bytes not coded yet, which start at `at`.
        private var held: [UInt8] = [], at = 0
        private var tokens: [Token] = []

        /// The packed bytes the caller has taken.
        mutating func drop(_ count: Int) { bits.out.removeFirst(count) }

        /// `last` ends the stream.
        mutating func write(_ bytes: [UInt8], last: Bool) {
            held += bytes
            // The longest match may still grow with the next piece.
            find(until: last ? held.count : held.count - longest)
            if at > window { held.removeFirst(at - window); at = window }
            var start = 0
            while tokens.count - start > blockTokens {
                block(tokens[start..<(start + blockTokens)], last: false, into: &bits)
                start += blockTokens
            }
            guard last else { tokens.removeFirst(start); return }
            block(tokens[start...], last: true, into: &bits)
            tokens = []
            bits.finish()
        }

        private mutating func find(until end: Int) {
            guard at < end else { return }
            let src = held, n = src.count
            var head = [Int](repeating: -1, count: 1 << 15)
            var prev = [Int](repeating: -1, count: window)
            func hash(_ i: Int) -> Int { ((Int(src[i]) << 10) ^ (Int(src[i + 1]) << 5) ^ Int(src[i + 2])) & 0x7fff }
            func remember(_ i: Int) {
                guard i + 2 < n else { return }
                let h = hash(i)
                prev[i & (window - 1)] = head[h]
                head[h] = i
            }
            for i in 0..<at { remember(i) }
            var i = at
            while i < end {
                var length = 0, distance = 0
                if i + 2 < n {
                    var at = head[hash(i)], tries = 128
                    let limit = Swift.min(longest, n - i)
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
            at = i
        }
    }

    private static let window = 32_768, longest = 258, blockTokens = 32_768
}

/// A DEFLATE decoder after zlib's puff.c.
struct Inflater {
    struct Corrupt: Error {}
    /// What is being read: a block's head, the rest of a stored one, or symbols of a coded one.
    private enum Reading { case head, stored(Int), coded(Huffman, Huffman) }
    private var reading = Reading.head, isLast = false
    /// Every block was read to its end.
    private(set) var ended = false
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
            guard pos < src.count else { throw Corrupt() }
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
        throw Corrupt()
    }

    /// Reads on until `out` holds `count` bytes (a match may give up to 257 more) or the stream ends: a few bytes that say
    /// gigabytes never become more than was asked for.
    mutating func read(until count: Int) throws {
        while out.count < count, !ended {
            switch reading {
            case .head: try head()
            case .stored(let left):
                guard left > 0 else { endBlock(); continue }
                let n = Swift.min(left, count - out.count)
                out += src[pos..<(pos + n)]
                pos += n
                reading = .stored(left - n)
            case .coded(let literals, let distances):
                while out.count < count {
                    guard try symbol(literals, distances) else { endBlock(); break }
                }
            }
        }
        // The end of a block that gives nothing more, seen at once.
        if case .stored(0) = reading { endBlock() }
    }

    private mutating func endBlock() {
        reading = .head
        ended = isLast
    }

    /// False at the end of the block.
    private mutating func symbol(_ literals: Huffman, _ distances: Huffman) throws -> Bool {
        let sym = try decode(literals)
        if sym < 256 { out.append(UInt8(sym)); return true }
        if sym == 256 { return false }
        let li = sym - 257
        guard li < 29 else { throw Corrupt() }
        let len = Self.lbase[li] + (try bits(Self.lext[li]))
        let di = try decode(distances)
        guard di < 30 else { throw Corrupt() }
        let d = Self.dbase[di] + (try bits(Self.dext[di]))
        guard d <= out.count else { throw Corrupt() }
        for _ in 0..<len { out.append(out[out.count - d]) }
        return true
    }

    private mutating func head() throws {
        isLast = try bits(1) == 1
        switch try bits(2) {
        case 0:
            bitBuf = 0; bitCnt = 0
            guard pos + 4 <= src.count else { throw Corrupt() }
            let len = Int(src[pos]) | Int(src[pos + 1]) << 8
            let nlen = Int(src[pos + 2]) | Int(src[pos + 3]) << 8
            guard len == ~nlen & 0xffff, pos + 4 + len <= src.count else { throw Corrupt() }
            pos += 4
            reading = .stored(len)
        case 1:
            var l = [Int](repeating: 8, count: 288)
            for i in 144..<256 { l[i] = 9 }
            for i in 256..<280 { l[i] = 7 }
            reading = .coded(Self.build(l), Self.build([Int](repeating: 5, count: 30)))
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
                    guard let prev = lengths.last else { throw Corrupt() }
                    lengths += [Int](repeating: prev, count: 3 + (try bits(2)))
                case 17: lengths += [Int](repeating: 0, count: 3 + (try bits(3)))
                default: lengths += [Int](repeating: 0, count: 11 + (try bits(7)))
                }
            }
            guard lengths.count == nlen + ndist else { throw Corrupt() }
            reading = .coded(Self.build(Array(lengths[0..<nlen])), Self.build(Array(lengths[nlen...])))
        default:
            throw Corrupt()
        }
    }
}
