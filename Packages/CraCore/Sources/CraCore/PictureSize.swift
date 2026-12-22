import Foundation

/// A picture file's kind and size, read from its first bytes: Windows and Linux put a picture on an easel without decoding it.
public struct PictureSize: Equatable, Sendable {
    /// The end its file's name gets.
    public var ending: String
    /// As it is shown: a photo taken upright is taller than wide, whatever its rows are.
    public var width, height: Double

    public init?(_ data: Data) {
        let b = [UInt8](data.prefix(1 << 20))
        func big(_ at: Int, _ n: Int = 2) -> Int? { at >= 0 && at + n <= b.count ? b[at..<at + n].reduce(0) { $0 << 8 | Int($1) } : nil }
        func little(_ at: Int, _ n: Int = 2) -> Int? { at >= 0 && at + n <= b.count ? b[at..<at + n].reversed().reduce(0) { $0 << 8 | Int($1) } : nil }
        func text(_ at: Int, _ s: String) -> Bool { at + s.utf8.count <= b.count && b[at..<at + s.utf8.count].elementsEqual(s.utf8) }
        var found: (String, Int?, Int?)?
        if b.starts(with: [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]) {
            found = ("png", big(16, 4), big(20, 4))
        } else if text(0, "GIF8") {
            found = ("gif", little(6), little(8))
        } else if text(0, "RIFF"), text(8, "WEBP") {
            if text(12, "VP8 ") { found = ("webp", little(26).map { $0 & 0x3FFF }, little(28).map { $0 & 0x3FFF }) }
            if text(12, "VP8X") { found = ("webp", little(24, 3).map { $0 + 1 }, little(27, 3).map { $0 + 1 }) }
            if text(12, "VP8L") { found = ("webp", little(21, 4).map { ($0 & 0x3FFF) + 1 }, little(21, 4).map { ($0 >> 14 & 0x3FFF) + 1 }) }
        } else if text(0, "BM"), let size = little(14, 4), size >= 40 {
            // A height below zero: its rows go down.
            found = ("bmp", little(18, 4), little(22, 4).map { Int(Int32(truncatingIfNeeded: $0).magnitude) })
        } else if b.starts(with: [0xFF, 0xD8]) {
            var at = 2, turned = false
            while found == nil, let mark = big(at), mark >> 8 == 0xFF {
                let kind = mark & 0xFF
                if kind == 0xFF { at += 1; continue }
                guard let length = big(at + 2), length >= 2 else { break }
                if (0xC0...0xCF).contains(kind), ![0xC4, 0xC8, 0xCC].contains(kind) {
                    let (h, w) = (big(at + 5), big(at + 7))
                    found = ("jpg", turned ? h : w, turned ? w : h)
                } else if kind == 0xE1, text(at + 4, "Exif") {
                    // The TIFF part: its first directory's Orientation, 5 to 8 for a picture on its side.
                    let tiff = at + 10, read = text(tiff, "II") ? little : big
                    if let entries = read(tiff + 4, 4), let count = read(tiff + entries, 2) {
                        for n in 0..<min(count, 100) where read(tiff + entries + 2 + n * 12, 2) == 0x112 {
                            turned = (5...8).contains(read(tiff + entries + 10 + n * 12, 2) ?? 1)
                        }
                    }
                }
                at += 2 + length
            }
        }
        guard case let (ending, w?, h?)? = found, w > 0, h > 0 else { return nil }
        (self.ending, width, height) = (ending, Double(w), Double(h))
    }
}
