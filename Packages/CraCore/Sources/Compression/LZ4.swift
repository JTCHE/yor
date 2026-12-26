// Apple's Compression for the shared files: here a raw LZ4 block (Firefox's session store); Deflate.swift and Stream.swift have the rest.

public struct compression_algorithm: Sendable { let raw: Int }
public let COMPRESSION_LZ4_RAW = compression_algorithm(raw: 0x101)

/// The number of bytes written, 0 for a block that isn't one or doesn't fit.
public func compression_decode_buffer(_ to: UnsafeMutablePointer<UInt8>, _ capacity: Int, _ from: UnsafePointer<UInt8>, _ count: Int,
                                      _ scratch: UnsafeMutableRawPointer?, _ algorithm: compression_algorithm) -> Int {
    var read = 0, written = 0
    /// A length's nibble, and the bytes that go on with it while they are 255.
    func length(_ nibble: UInt8) -> Int? {
        var n = Int(nibble)
        guard n == 15 else { return n }
        while true {
            guard read < count else { return nil }
            let more = from[read]
            read += 1
            n += Int(more)
            if more != 255 { return n }
        }
    }
    while read < count {
        let token = from[read]
        read += 1
        guard let literals = length(token >> 4), literals <= count - read, literals <= capacity - written else { return 0 }
        (to + written).update(from: from + read, count: literals)
        read += literals
        written += literals
        if read == count { return written }   // The last sequence is literals alone.
        guard count - read >= 2 else { return 0 }
        let back = Int(from[read]) | Int(from[read + 1]) << 8
        read += 2
        guard back > 0, back <= written, let match = length(token & 15).map({ $0 + 4 }), match <= capacity - written else { return 0 }
        for _ in 0..<match { to[written] = to[written - back]; written += 1 }   // Byte by byte: a match may overlap itself.
    }
    return written
}
