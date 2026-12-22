import Foundation

/// AES-256-GCM (FIPS 197, NIST SP 800-38D), opening alone, with a 96-bit nonce and a 128-bit tag: how Chromium's browsers
/// encrypt on Windows. For the few kilobytes of an import, on the person's own computer: it isn't constant-time.
public enum AES256GCM {
    /// The plain text, or nil when the tag says the key or the data is another.
    public static func open(_ sealed: Data, nonce: Data, key: Data, authenticating extra: Data = Data()) -> Data? {
        guard key.count == 32, nonce.count == 12, sealed.count >= 16 else { return nil }
        let bytes = [UInt8](sealed), text = bytes.dropLast(16), rounds = Self.rounds([UInt8](key))
        var counter = [UInt8](nonce) + [0, 0, 0, 1]
        let mask = encrypt(counter, rounds)
        let hash = Hash(key: encrypt([UInt8](repeating: 0, count: 16), rounds))
        let tag = zip(hash.of([UInt8](extra), Array(text)), mask).map { $0 ^ $1 }
        guard zip(tag, bytes.suffix(16)).reduce(0, { $0 | $1.0 ^ $1.1 }) == 0 else { return nil }
        var out = Data(capacity: text.count), at = text.startIndex
        while at < text.endIndex {
            for i in (12...15).reversed() { counter[i] &+= 1; if counter[i] != 0 { break } }
            let end = min(at + 16, text.endIndex)
            out.append(contentsOf: zip(text[at..<end], encrypt(counter, rounds)).map { $0 ^ $1 })
            at = end
        }
        return out
    }

    // MARK: AES

    private static let box: [UInt8] = {
        var box = [UInt8](repeating: 0x63, count: 256), p: UInt8 = 1, q: UInt8 = 1
        repeat {
            p ^= doubled(p)                                   // times 3
            q ^= q << 1; q ^= q << 2; q ^= q << 4             // divided by 3
            if q & 0x80 != 0 { q ^= 0x09 }
            func turned(_ n: UInt8) -> UInt8 { q << n | q >> (8 - n) }
            box[Int(p)] = q ^ turned(1) ^ turned(2) ^ turned(3) ^ turned(4) ^ 0x63
        } while p != 1
        return box
    }()

    private static func doubled(_ a: UInt8) -> UInt8 { a << 1 ^ (a & 0x80 != 0 ? 0x1b : 0) }

    private static func rounds(_ key: [UInt8]) -> [[UInt8]] {
        var words = (0..<8).map { Array(key[$0 * 4..<$0 * 4 + 4]) }, constant: UInt8 = 1
        for i in 8..<60 {
            var word = words[i - 1]
            if i % 8 == 0 {
                word = [word[1], word[2], word[3], word[0]].map { box[Int($0)] }
                word[0] ^= constant
                constant = doubled(constant)
            } else if i % 8 == 4 {
                word = word.map { box[Int($0)] }
            }
            words.append(zip(words[i - 8], word).map { $0 ^ $1 })
        }
        return (0..<15).map { r in words[r * 4..<r * 4 + 4].flatMap { $0 } }
    }

    private static func encrypt(_ block: [UInt8], _ rounds: [[UInt8]]) -> [UInt8] {
        var s = block, next = block
        for i in 0..<16 { s[i] ^= rounds[0][i] }
        for round in 1...14 {
            for column in 0..<4 { for row in 0..<4 { next[column * 4 + row] = box[Int(s[(column + row) % 4 * 4 + row])] } }
            if round < 14 {
                for c in stride(from: 0, to: 16, by: 4) {
                    let (a, b, d, e) = (next[c], next[c + 1], next[c + 2], next[c + 3]), all = a ^ b ^ d ^ e
                    next[c] = a ^ all ^ doubled(a ^ b)
                    next[c + 1] = b ^ all ^ doubled(b ^ d)
                    next[c + 2] = d ^ all ^ doubled(d ^ e)
                    next[c + 3] = e ^ all ^ doubled(e ^ a)
                }
            }
            for i in 0..<16 { s[i] = next[i] ^ rounds[round][i] }
        }
        return s
    }

    // MARK: GHASH

    private struct Hash {
        private let high: UInt64, low: UInt64
        init(key: [UInt8]) { (high, low) = (Self.word(key[0..<8]), Self.word(key[8..<16])) }

        private static func word(_ bytes: ArraySlice<UInt8>) -> UInt64 { bytes.reduce(0) { $0 << 8 | UInt64($1) } }

        func of(_ extra: [UInt8], _ text: [UInt8]) -> [UInt8] {
            var y: (high: UInt64, low: UInt64) = (0, 0)
            func add(_ high: UInt64, _ low: UInt64) {
                var v = (high: self.high, low: self.low), z: (high: UInt64, low: UInt64) = (0, 0)
                let x = (high: y.high ^ high, low: y.low ^ low)
                for bit in 0..<128 {
                    if (bit < 64 ? x.high >> (63 - bit) : x.low >> (127 - bit)) & 1 == 1 { z.high ^= v.high; z.low ^= v.low }
                    let odd = v.low & 1 == 1
                    v = (v.high >> 1 ^ (odd ? 0xE1 << 56 : 0), v.low >> 1 | v.high << 63)
                }
                y = z
            }
            for part in [extra, text] {
                for start in stride(from: 0, to: part.count, by: 16) {
                    var block = Array(part[start..<min(start + 16, part.count)])
                    block += [UInt8](repeating: 0, count: 16 - block.count)
                    add(Self.word(block[0..<8]), Self.word(block[8..<16]))
                }
            }
            add(UInt64(extra.count) * 8, UInt64(text.count) * 8)
            return [y.high, y.low].flatMap { word in (0..<8).map { UInt8(truncatingIfNeeded: word >> (56 - 8 * $0)) } }
        }
    }
}
