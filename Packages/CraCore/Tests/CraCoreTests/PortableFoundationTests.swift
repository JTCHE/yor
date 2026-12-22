import Foundation
import Testing
@testable import CraCore

/// What CraCore brings where Apple's frameworks are missing (Windows, Linux) behaves as Apple's does.
/// The Mac runs the same checks on the real ones.
@Suite struct PortableFoundationTests {
    @Test func rectanglesThatOnlyTouchDoNotIntersect() {
        let a = CGRect(x: 0, y: 0, width: 10, height: 10)
        #expect(!a.intersects(CGRect(x: 10, y: 0, width: 10, height: 10)))
        #expect(!a.intersects(CGRect(x: 0, y: 10, width: 10, height: 10)))
        #expect(a.intersects(CGRect(x: 9.5, y: 9.5, width: 10, height: 10)))
        #expect(!a.intersects(.null))
        #expect(a.contains(a) && !a.contains(CGRect(x: 5, y: 5, width: 6, height: 2)))
    }

    @Test func deflateReadsBackAndShrinks() throws {
        var g = SystemRandomNumberGenerator()
        let noise = Data((0..<70_000).map { _ in UInt8.random(in: 0...255, using: &g) })
        let text = Data(String(repeating: "{\"title\":\"Board\",\"items\":[1,2,3]}", count: 3_000).utf8)
        for data in [Data(), Data([7]), Data("abcabcabcabc".utf8), text, noise, noise + text + noise] {
            let packed = try (data as NSData).compressed(using: .zlib) as Data
            #expect(try (packed as NSData).decompressed(using: .zlib) as Data == data)
        }
        #expect((try (text as NSData).compressed(using: .zlib) as Data).count < text.count / 50)
        // Base64, as a shared easel's pictures travel: 6 bits a character, so three quarters of its size.
        let base64 = noise.base64EncodedData()
        let packed64 = try (base64 as NSData).compressed(using: .zlib) as Data
        #expect(try (packed64 as NSData).decompressed(using: .zlib) as Data == base64)
        #expect(packed64.count < base64.count * 77 / 100)
        #expect((try (noise as NSData).compressed(using: .zlib) as Data).count < noise.count + 100)
    }
}
