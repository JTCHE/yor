/// Raw deflate (RFC 1951), for a plugin's ZIP where the system has no unzip to run.
enum Inflate {
    /// Nil for what isn't deflate, or gives more than `most` bytes.
    static func inflated(_ packed: ArraySlice<UInt8>, most: Int) -> [UInt8]? {
        var reader = Bits(packed), out: [UInt8] = []
        out.reserveCapacity(min(most, 1 << 20))
        while true {
            guard let last = reader.take(1), let kind = reader.take(2) else { return nil }
            switch kind {
            case 0:
                guard let block = reader.stored(), out.count + block.count <= most else { return nil }
                out += block
            case 1, 2:
                guard let (literals, distances) = kind == 1 ? (Codes.fixedLiterals, Codes.fixedDistances) : reader.codes(),
                      copy(&reader, literals, distances, into: &out, most: most) else { return nil }
            default: return nil
            }
            if last == 1 { return out }
        }
    }

    private static let lengths: [(base: Int, extra: Int)] = [(3, 0), (4, 0), (5, 0), (6, 0), (7, 0), (8, 0), (9, 0), (10, 0), (11, 1), (13, 1), (15, 1), (17, 1), (19, 2), (23, 2), (27, 2), (31, 2),
                                                             (35, 3), (43, 3), (51, 3), (59, 3), (67, 4), (83, 4), (99, 4), (115, 4), (131, 5), (163, 5), (195, 5), (227, 5), (258, 0)]
    private static let distances: [(base: Int, extra: Int)] = [(1, 0), (2, 0), (3, 0), (4, 0), (5, 1), (7, 1), (9, 2), (13, 2), (17, 3), (25, 3), (33, 4), (49, 4), (65, 5), (97, 5), (129, 6), (193, 6), (257, 7), (385, 7),
                                                               (513, 8), (769, 8), (1025, 9), (1537, 9), (2049, 10), (3073, 10), (4097, 11), (6145, 11), (8193, 12), (12289, 12), (16385, 13), (24577, 13)]

    private static func copy(_ reader: inout Bits, _ literals: Codes, _ far: Codes, into out: inout [UInt8], most: Int) -> Bool {
        while true {
            guard let symbol = reader.symbol(literals) else { return false }
            if symbol == 256 { return true }
            if symbol < 256 {
                guard out.count < most else { return false }
                out.append(UInt8(symbol))
                continue
            }
            guard symbol - 257 < lengths.count, let more = reader.take(lengths[symbol - 257].extra),
                  let code = reader.symbol(far), code < distances.count, let further = reader.take(distances[code].extra) else { return false }
            let length = lengths[symbol - 257].base + more, back = distances[code].base + further
            guard back <= out.count, out.count + length <= most else { return false }
            // Byte by byte: a match may overlap itself.
            for _ in 0..<length { out.append(out[out.count - back]) }
        }
    }

    /// Huffman codes, canonical: how many there are of each length, and their symbols in order.
    struct Codes {
        var counts = [Int](repeating: 0, count: 16)
        var symbols: [Int] = []
        init(_ lengths: [Int]) {
            for length in lengths where length > 0 { counts[length] += 1 }
            for length in 1...15 { for (symbol, own) in lengths.enumerated() where own == length { symbols.append(symbol) } }
        }
        static let fixedLiterals = Codes([Int](repeating: 8, count: 144) + [Int](repeating: 9, count: 112) + [Int](repeating: 7, count: 24) + [Int](repeating: 8, count: 8))
        static let fixedDistances = Codes([Int](repeating: 5, count: 30))
    }

    struct Bits {
        private let bytes: ArraySlice<UInt8>
        private var at: Int
        private var held = 0, count = 0
        init(_ bytes: ArraySlice<UInt8>) { (self.bytes, at) = (bytes, bytes.startIndex) }

        mutating func take(_ n: Int) -> Int? {
            while count < n {
                guard at < bytes.endIndex else { return nil }
                held |= Int(bytes[at]) << count
                at += 1
                count += 8
            }
            defer { held >>= n; count -= n }
            return held & (1 << n - 1)
        }

        mutating func symbol(_ codes: Codes) -> Int? {
            var code = 0, first = 0, index = 0
            for length in 1...15 {
                guard let bit = take(1) else { return nil }
                code |= bit
                let n = codes.counts[length]
                if code - first < n { return codes.symbols[index + code - first] }
                index += n
                first = (first + n) << 1
                code <<= 1
            }
            return nil
        }

        /// A block of plain bytes, from the next whole byte.
        mutating func stored() -> ArraySlice<UInt8>? {
            (held, count) = (0, 0)
            guard let size = take(16), let check = take(16), size == ~check & 0xffff, at + size <= bytes.endIndex else { return nil }
            defer { at += size }
            return bytes[at..<(at + size)]
        }

        /// The codes a block starts with.
        mutating func codes() -> (Codes, Codes)? {
            guard let literals = take(5).map({ $0 + 257 }), let far = take(5).map({ $0 + 1 }), let own = take(4).map({ $0 + 4 }), literals <= 286, far <= 30 else { return nil }
            var lengths = [Int](repeating: 0, count: 19)
            for place in [16, 17, 18, 0, 8, 7, 9, 6, 10, 5, 11, 4, 12, 3, 13, 2, 14, 1, 15].prefix(own) {
                guard let length = take(3) else { return nil }
                lengths[place] = length
            }
            let codes = Codes(lengths)
            var all: [Int] = []
            while all.count < literals + far {
                guard let symbol = symbol(codes) else { return nil }
                switch symbol {
                case 0..<16: all.append(symbol)
                case 16:
                    guard let last = all.last, let n = take(2) else { return nil }
                    all += [Int](repeating: last, count: n + 3)
                default:
                    guard let n = take(symbol == 17 ? 3 : 7) else { return nil }
                    all += [Int](repeating: 0, count: n + (symbol == 17 ? 3 : 11))
                }
            }
            guard all.count == literals + far, all[256] > 0 else { return nil }
            return (Codes(Array(all[..<literals])), Codes(Array(all[literals...])))
        }
    }
}
