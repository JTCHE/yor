import Foundation
import Testing
@testable import CraCore

/// A plugin's ZIP where there is no unzip (Python's zipfile and zlib made these).
@Suite struct LiveFolderPluginZipTests {
    static let zip = Data(base64Encoded: "UEsDBBQAAAAIAAAAgV0LmbF+jwAAACAcAAAPAAAAY3JhYi9yZWFkbWUudHh07cwxCsMgAEDRqySbEHBxEIJOASEg2YSAiymWoO1UIcHb9wyFjn99w1s+x6MN9/F+Da3k5330JocFBEEQBEEQBEEQBEHwdxyFTfoqtZvTKam35pWYTJRlD6m7McfU5uKtWbOqYQtV5dVYX+aWYh5dT2EvMppJKN82LZU7Ta/l0skKZmZmZmZmZmZmZuZ/zV9QSwMEFAAAAAAAAACBXc9iIBkFAAAABQAAAA4AAABjcmFiL3BsYWluLnR4dHBsYWluUEsBAhQDFAAAAAgAAACBXQuZsX6PAAAAIBwAAA8AAAAAAAAAAAAAAIABAAAAAGNyYWIvcmVhZG1lLnR4dFBLAQIUAxQAAAAAAAAAgV3PYiAZBQAAAAUAAAAOAAAAAAAAAAAAAACAAbwAAABjcmFiL3BsYWluLnR4dFBLBQYAAAAAAgACAHkAAADtAAAAAAA=")!

    @Test func eachFileIsUnpacked() throws {
        let entries = try LiveFolderPluginZip.entries(Self.zip)
        #expect(entries.map(\.name) == ["crab/readme.txt", "crab/plain.txt"])
        let expected = String(repeating: "Crabs walk sideways. ", count: 200) + String((0..<3000).map { Character(UnicodeScalar(UInt8(33 + ($0 * $0 * 7) % 90))) })
        #expect(String(decoding: try LiveFolderPluginZip.contents(entries[0], in: Self.zip), as: UTF8.self) == expected)
        #expect(try LiveFolderPluginZip.contents(entries[1], in: Self.zip) == Data("plain".utf8))
    }

    @Test func fixedCodesAndPlainBlocks() {
        #expect(Inflate.inflated(ArraySlice(Data(base64Encoded: "S0xKTkRCKQA=")!), most: 16) == Array("abcabcabcabcabcd".utf8))
        #expect(Inflate.inflated([1, 3, 0, 252, 255, 97, 98, 99], most: 3) == Array("abc".utf8))
    }

    @Test func aBrokenOrGreedyOneIsRefused() throws {
        #expect(Inflate.inflated(ArraySlice(Data(base64Encoded: "S0xKTkRCKQA=")!), most: 15) == nil)
        for bytes: ArraySlice<UInt8> in [[], [1], [7], [1, 3, 0, 0, 0, 97, 98, 99], [5, 255, 255, 255, 255, 255]] { #expect(Inflate.inflated(bytes, most: 100) == nil) }
        // Any byte changed: no crash, and never more than it says.
        var entry = try LiveFolderPluginZip.entries(Self.zip)[0]
        for at in stride(from: 45, to: 45 + entry.packed, by: 7) {
            var broken = Self.zip
            broken[at] ^= 0x55
            if let got = try? LiveFolderPluginZip.contents(entry, in: broken) { #expect(got.count == entry.size) }
        }
        entry.header = Self.zip.count - 10
        #expect(throws: LiveFolderPluginError.self) { try LiveFolderPluginZip.contents(entry, in: Self.zip) }
    }
}
