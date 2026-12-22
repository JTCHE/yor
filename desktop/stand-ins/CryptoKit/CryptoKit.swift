// The hashes the shared files name from CryptoKit: Arc's cached icons are named by MD5, a Chromium cookie carries its host's
// SHA-256, and its key is made with HMAC-SHA1. For reading other browsers' files, not for keeping secrets.
import Foundation

/// A Merkle–Damgård hash of 64-byte blocks: the message, 0x80, zeros, and its length in bits.
private func blocks(_ data: Data, bigEndianLength: Bool, _ body: ([UInt8]) -> Void) {
    var message = [UInt8](data)
    let bits = UInt64(message.count) * 8
    message.append(0x80)
    while message.count % 64 != 56 { message.append(0) }
    for i in 0..<8 { message.append(UInt8(truncatingIfNeeded: bits >> UInt64(8 * (bigEndianLength ? 7 - i : i)))) }
    for start in stride(from: 0, to: message.count, by: 64) { body(Array(message[start..<start + 64])) }
}

private func rotl(_ x: UInt32, _ n: UInt32) -> UInt32 { x << n | x >> (32 - n) }
private func rotr(_ x: UInt32, _ n: UInt32) -> UInt32 { x >> n | x << (32 - n) }
private func big(_ b: [UInt8], _ i: Int) -> UInt32 { UInt32(b[i]) << 24 | UInt32(b[i + 1]) << 16 | UInt32(b[i + 2]) << 8 | UInt32(b[i + 3]) }
private func bytes(_ words: [UInt32], littleEndian: Bool = false) -> [UInt8] {
    words.flatMap { w in (0..<4).map { UInt8(truncatingIfNeeded: w >> UInt32(8 * (littleEndian ? $0 : 3 - $0))) } }
}

public enum Insecure {
    public enum MD5 {
        private static let shifts: [UInt32] = [7, 12, 17, 22, 5, 9, 14, 20, 4, 11, 16, 23, 6, 10, 15, 21]
        private static let table: [UInt32] = (0..<64).map { UInt32(abs(sin(Double($0 + 1))) * 4_294_967_296) }

        public static func hash(data: Data) -> [UInt8] {
            var h: [UInt32] = [0x6745_2301, 0xefcd_ab89, 0x98ba_dcfe, 0x1032_5476]
            blocks(data, bigEndianLength: false) { block in
                var (a, b, c, d) = (h[0], h[1], h[2], h[3])
                for i in 0..<64 {
                    let f: UInt32, g: Int
                    switch i / 16 {
                    case 0: (f, g) = (b & c | ~b & d, i)
                    case 1: (f, g) = (d & b | ~d & c, (5 * i + 1) % 16)
                    case 2: (f, g) = (b ^ c ^ d, (3 * i + 5) % 16)
                    default: (f, g) = (c ^ (b | ~d), 7 * i % 16)
                    }
                    let word = big(block, g * 4).byteSwapped
                    let sum = a &+ f &+ table[i] &+ word
                    (a, d, c, b) = (d, c, b, b &+ rotl(sum, shifts[i / 16 * 4 + i % 4]))
                }
                h[0] &+= a; h[1] &+= b; h[2] &+= c; h[3] &+= d
            }
            return bytes(h, littleEndian: true)
        }
    }

    public enum SHA1 {
        public static func hash(data: Data) -> [UInt8] {
            var h: [UInt32] = [0x6745_2301, 0xefcd_ab89, 0x98ba_dcfe, 0x1032_5476, 0xc3d2_e1f0]
            blocks(data, bigEndianLength: true) { block in
                var w = (0..<16).map { big(block, $0 * 4) }
                for i in 16..<80 { w.append(rotl(w[i - 3] ^ w[i - 8] ^ w[i - 14] ^ w[i - 16], 1)) }
                var (a, b, c, d, e) = (h[0], h[1], h[2], h[3], h[4])
                for i in 0..<80 {
                    let f: UInt32, k: UInt32
                    switch i / 20 {
                    case 0: (f, k) = (b & c | ~b & d, 0x5a82_7999)
                    case 1: (f, k) = (b ^ c ^ d, 0x6ed9_eba1)
                    case 2: (f, k) = (b & c | b & d | c & d, 0x8f1b_bcdc)
                    default: (f, k) = (b ^ c ^ d, 0xca62_c1d6)
                    }
                    let sum = rotl(a, 5) &+ f &+ e &+ k &+ w[i]
                    (e, d, c, b, a) = (d, c, rotl(b, 30), a, sum)
                }
                h[0] &+= a; h[1] &+= b; h[2] &+= c; h[3] &+= d; h[4] &+= e
            }
            return bytes(h)
        }
    }
}

public struct SHA256 {
    private static let primes: [Int] = { var out: [Int] = [], n = 2; while out.count < 64 { if out.allSatisfy({ n % $0 != 0 }) { out.append(n) }; n += 1 }; return out }()
    /// The first 32 bits of the fraction of each prime's root, found in whole numbers: a Double's cube root isn't exact enough
    /// on every machine.
    private static func fraction(_ prime: Int, power: Int) -> UInt32 {
        // The largest r with r^power <= prime * 2^(32 * power), by bits; its low 32 are the fraction.
        func fits(_ r: UInt64) -> Bool {
            var product: [UInt32] = [1]
            for _ in 0..<power { product = multiply(product, r) }
            var target = [UInt32](repeating: 0, count: power) + [UInt32(prime)]
            while target.count < product.count { target.append(0) }
            while product.count < target.count { product.append(0) }
            for i in target.indices.reversed() where product[i] != target[i] { return product[i] < target[i] }
            return true
        }
        var root: UInt64 = 0
        for bit in (0..<37).reversed() where fits(root | 1 << UInt64(bit)) { root |= 1 << UInt64(bit) }
        return UInt32(truncatingIfNeeded: root)
    }
    private static func multiply(_ a: [UInt32], _ b: UInt64) -> [UInt32] {
        var out = [UInt32](repeating: 0, count: a.count + 2)
        for (j, word) in [UInt32(truncatingIfNeeded: b), UInt32(b >> 32)].enumerated() {
            var carry: UInt64 = 0
            for i in a.indices {
                let sum = UInt64(a[i]) * UInt64(word) + UInt64(out[i + j]) + carry
                out[i + j] = UInt32(truncatingIfNeeded: sum)
                carry = sum >> 32
            }
            out[a.count + j] = UInt32(truncatingIfNeeded: UInt64(out[a.count + j]) + carry)
        }
        return out
    }
    private static let start = primes.prefix(8).map { fraction($0, power: 2) }
    private static let table = primes.map { fraction($0, power: 3) }

    public typealias Digest = [UInt8]

    /// Every file Cra saves goes through here (JSONStore), the archive's megabytes too: no array is made on the way.
    public static func hash(data: Data) -> Digest {
        var it = SHA256()
        it.update(data: data)
        return it.finalize()
    }

    private var h = start
    /// What came after the last whole block, and how many bytes came in all.
    private var rest: [UInt8] = []
    private var count: UInt64 = 0

    public init() { rest.reserveCapacity(128) }

    public mutating func update(data: Data) {
        count += UInt64(data.count)
        var from = 0
        if !rest.isEmpty {
            from = min(64 - rest.count, data.count)
            rest.append(contentsOf: data.prefix(from))
            guard rest.count == 64 else { return }
            rest.withUnsafeBytes { Self.add($0, 0..<64, to: &h) }
            rest.removeAll(keepingCapacity: true)
        }
        let end = from + (data.count - from) / 64 * 64
        if end > from { data.withUnsafeBytes { Self.add($0, from..<end, to: &h) } }
        rest.append(contentsOf: data.dropFirst(end))
    }

    public func finalize() -> Digest {
        var h = h, end = rest + [0x80]
        while end.count % 64 != 56 { end.append(0) }
        for i in 0..<8 { end.append(UInt8(truncatingIfNeeded: (count * 8) >> UInt64(8 * (7 - i)))) }
        end.withUnsafeBytes { Self.add($0, 0..<$0.count, to: &h) }
        return bytes(h)
    }

    /// The blocks of 64 bytes in `range`.
    private static func add(_ bytes: UnsafeRawBufferPointer, _ range: Range<Int>, to h: inout [UInt32]) {
        table.withUnsafeBufferPointer { k in
            withUnsafeTemporaryAllocation(of: UInt32.self, capacity: 64) { w in
                for at in stride(from: range.lowerBound, to: range.upperBound, by: 64) {
                    for i in 0..<16 { w[i] = UInt32(bigEndian: bytes.loadUnaligned(fromByteOffset: at + i * 4, as: UInt32.self)) }
                    for i in 16..<64 {
                        let s0 = rotr(w[i - 15], 7) ^ rotr(w[i - 15], 18) ^ w[i - 15] >> 3
                        let s1 = rotr(w[i - 2], 17) ^ rotr(w[i - 2], 19) ^ w[i - 2] >> 10
                        w[i] = w[i - 16] &+ s0 &+ w[i - 7] &+ s1
                    }
                    var (a, b, c, d) = (h[0], h[1], h[2], h[3]), (e, f, g, last) = (h[4], h[5], h[6], h[7])
                    for i in 0..<64 {
                        let s1 = rotr(e, 6) ^ rotr(e, 11) ^ rotr(e, 25), choice = e & f ^ ~e & g
                        let t1 = last &+ s1 &+ choice &+ k[i] &+ w[i]
                        let s0 = rotr(a, 2) ^ rotr(a, 13) ^ rotr(a, 22), most = a & b ^ a & c ^ b & c
                        (last, g, f, e, d, c, b, a) = (g, f, e, d &+ t1, c, b, a, t1 &+ s0 &+ most)
                    }
                    h[0] &+= a; h[1] &+= b; h[2] &+= c; h[3] &+= d; h[4] &+= e; h[5] &+= f; h[6] &+= g; h[7] &+= last
                }
            }
        }
    }
}
