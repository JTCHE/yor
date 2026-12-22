import Compression
import Foundation

// What Tests/StoreTests.swift uses of macOS that the shell doesn't, for scripts/test-desktop-store.sh.

/// An image's size, from its PNG header.
struct NSBitmapImageRep {
    let pixelsWide: Int, pixelsHigh: Int
    init?(data: Data) {
        let bytes = [UInt8](data.prefix(24))
        guard bytes.count == 24, bytes.starts(with: [0x89, 0x50, 0x4e, 0x47]) else { return nil }
        let number = { (at: Int) in bytes[at..<at + 4].reduce(0) { $0 << 8 | Int($1) } }
        (pixelsWide, pixelsHigh) = (number(16), number(20))
    }
}

/// A PNG `side` px square as far as its header, an SQL blob literal.
func squarePNGHeader(_ side: Int) -> String {
    "X'89504e470d0a1a0a0000000d49484452" + String(format: "%08x%08x", side, side) + "0802000000'"
}

/// One raw LZ4 block of literals alone.
func compression_encode_buffer(_ to: UnsafeMutablePointer<UInt8>, _ capacity: Int, _ from: UnsafePointer<UInt8>, _ count: Int,
                               _ scratch: UnsafeMutableRawPointer?, _ algorithm: compression_algorithm) -> Int {
    var out: [UInt8] = [UInt8(min(count, 15)) << 4]
    if count >= 15 {
        var rest = count - 15
        while rest >= 255 { out.append(255); rest -= 255 }
        out.append(UInt8(rest))
    }
    out += UnsafeBufferPointer(start: from, count: count)
    guard out.count <= capacity else { return 0 }
    to.update(from: out, count: out.count)
    return out.count
}
