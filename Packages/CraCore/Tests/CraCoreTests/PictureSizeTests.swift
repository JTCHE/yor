import CraCore
import Foundation
import Testing

@Suite struct PictureSizeTests {
    private func read(_ bytes: [UInt8]) -> PictureSize? { PictureSize(Data(bytes)) }
    private func size(_ s: PictureSize?) -> [Double] { s.map { [$0.width, $0.height] } ?? [] }

    @Test func eachKindTellsItsSize() {
        let png: [UInt8] = [0x89, 0x50, 0x4E, 0x47, 13, 10, 26, 10, 0, 0, 0, 13] + Array("IHDR".utf8) + [0, 0, 3, 0x20, 0, 0, 1, 0x2C]
        #expect(read(png)?.ending == "png" && size(read(png)) == [800, 300])
        let gif = Array("GIF89a".utf8) + [0x20, 3, 0x2C, 1]
        #expect(read(gif)?.ending == "gif" && size(read(gif)) == [800, 300])
        let riff = Array("RIFF".utf8) + [0, 0, 0, 0] + Array("WEBP".utf8)
        #expect(size(read(riff + Array("VP8X".utf8) + [10, 0, 0, 0, 0, 0, 0, 0, 0x1F, 3, 0, 0x2B, 1, 0])) == [800, 300])
        #expect(size(read(riff + Array("VP8 ".utf8) + [0, 0, 0, 0, 0, 0, 0, 0x9D, 1, 0x2A, 0x20, 3, 0x2C, 1])) == [800, 300])
        // 799 | 299 << 14
        #expect(size(read(riff + Array("VP8L".utf8) + [0, 0, 0, 0, 0x2F, 0x1F, 0xC3, 0x4A, 0])) == [800, 300])
        let bmp = Array("BM".utf8) + [UInt8](repeating: 0, count: 12) + [40, 0, 0, 0, 0x20, 3, 0, 0, 0xD4, 0xFE, 0xFF, 0xFF]
        #expect(read(bmp)?.ending == "bmp" && size(read(bmp)) == [800, 300])
    }

    @Test func aPhotoTakenUprightIsTallerThanWide() {
        let frame: [UInt8] = [0xFF, 0xC0, 0, 17, 8, 1, 0x2C, 3, 0x20, 3]
        #expect(size(read([0xFF, 0xD8, 0xFF, 0xDB, 0, 4, 1, 2] + frame)) == [800, 300])
        func exif(_ way: UInt8) -> [UInt8] {
            [0xFF, 0xD8, 0xFF, 0xE1, 0, 34] + Array("Exif".utf8) + [0, 0] + Array("MM".utf8) + [0, 42, 0, 0, 0, 8, 0, 1, 1, 0x12, 0, 3, 0, 0, 0, 1, 0, way, 0, 0, 0, 0, 0, 0] + frame
        }
        #expect(size(read(exif(6))) == [300, 800] && size(read(exif(3))) == [800, 300] && read(exif(6))?.ending == "jpg")
    }

    @Test func anythingElseIsNoPicture() {
        #expect(read([]) == nil && read([0xFF, 0xD8]) == nil && read([0xFF, 0xD8, 0xFF, 0xE0, 0, 0]) == nil && read(Array("<svg/>".utf8)) == nil)
        #expect(read([0x89, 0x50, 0x4E, 0x47, 13, 10, 26, 10]) == nil && read(Array("RIFF0000WEBPVP8X".utf8)) == nil)
    }
}
