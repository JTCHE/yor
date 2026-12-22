import CraCore
import Foundation
import Testing

private func hex(_ text: String) -> Data {
    let digits = text.compactMap(\.hexDigitValue)
    return Data(stride(from: 0, to: digits.count, by: 2).map { UInt8(digits[$0] << 4 | digits[$0 + 1]) })
}

/// The GCM specification's own cases for a 256-bit key and a 96-bit nonce (McGrew and Viega, The Galois/Counter Mode of
/// Operation, appendix B, test cases 13 to 16).
struct AES256GCMTests {
    struct Case { var key, nonce, text, extra, sealed, tag: String }
    static let long = "feffe9928665731c6d6a8f9467308308feffe9928665731c6d6a8f9467308308"
    static let text = "d9313225f88406e5a55909c5aff5269a86a7a9531534f7da2e4c303d8a318a721c3c0c95956809532fcf0e2449a6b525b16aedf5aa0de657ba637b391aafd255"
    static let sealed = "522dc1f099567d07f47f37a32a84427d643a8cdcbfe5c0c97598a2bd2555d1aa8cb08e48590dbb3da7b08b1056828838c5f61e6393ba7a0abcc9f662898015ad"
    static let cases = [
        Case(key: String(repeating: "0", count: 64), nonce: String(repeating: "0", count: 24), text: "", extra: "", sealed: "", tag: "530f8afbc74536b9a963b4f1c4cb738b"),
        Case(key: String(repeating: "0", count: 64), nonce: String(repeating: "0", count: 24), text: String(repeating: "0", count: 32), extra: "",
             sealed: "cea7403d4d606b6e074ec5d3baf39d18", tag: "d0d1c8a799996bf0265b98b5d48ab919"),
        Case(key: long, nonce: "cafebabefacedbaddecaf888", text: text, extra: "", sealed: sealed, tag: "b094dac5d93471bdec1a502270e3cc6c"),
        Case(key: long, nonce: "cafebabefacedbaddecaf888", text: String(text.dropLast(8)), extra: "feedfacedeadbeeffeedfacedeadbeefabaddad2",
             sealed: String(sealed.dropLast(8)), tag: "76fc6ece0f4e1768cddf8853bb2d551b"),
    ]

    @Test(arguments: 0..<4) func thePublishedCases(_ n: Int) {
        let c = Self.cases[n]
        #expect(AES256GCM.open(hex(c.sealed + c.tag), nonce: hex(c.nonce), key: hex(c.key), authenticating: hex(c.extra)) == hex(c.text))
    }

    @Test func anythingElseIsRefused() {
        let c = Self.cases[2]
        var sealed = hex(c.sealed + c.tag)
        #expect(AES256GCM.open(sealed, nonce: hex(c.nonce), key: hex(String(c.key.dropLast(2)) + "09")) == nil)
        #expect(AES256GCM.open(sealed, nonce: hex(c.nonce), key: hex(c.key), authenticating: Data([1])) == nil)
        sealed[5] ^= 1
        #expect(AES256GCM.open(sealed, nonce: hex(c.nonce), key: hex(c.key)) == nil)
        #expect(AES256GCM.open(Data(count: 15), nonce: hex(c.nonce), key: hex(c.key)) == nil)
        #expect(AES256GCM.open(Data(count: 16), nonce: Data(count: 11), key: hex(c.key)) == nil)
    }
}

struct WindowsBrowserSecretsTests {
    @Test func aValueSaysHowItIsKept() {
        #expect(WindowsBrowserSecrets.kind(of: Data("v10abc".utf8)) == .browserKey)
        #expect(WindowsBrowserSecrets.kind(of: Data("v20abc".utf8)) == .bound)
        #expect(WindowsBrowserSecrets.kind(of: hex("01000000d08c9ddf0115d1118c7a00c04fc297eb")) == .person)
    }

    @Test func theKeyInLocalState() {
        func state(_ key: String) -> Data { Data(#"{"os_crypt":{"audit_enabled":true,"encrypted_key":"\#(key)"},"profile":{}}"#.utf8) }
        #expect(WindowsBrowserSecrets.protectedKey(localState: state((Data("DPAPI".utf8) + [1, 2, 3]).base64EncodedString())) == Data([1, 2, 3]))
        #expect(WindowsBrowserSecrets.protectedKey(localState: state(Data([1, 2, 3, 4, 5, 6]).base64EncodedString())) == nil)
        #expect(WindowsBrowserSecrets.protectedKey(localState: state("not base64!")) == nil)
        #expect(WindowsBrowserSecrets.protectedKey(localState: Data(#"{"profile":{}}"#.utf8)) == nil)
        #expect(WindowsBrowserSecrets.protectedKey(localState: Data("{".utf8)) == nil)
    }

    /// GCM's test case 14 as a browser would have written it.
    @Test func aValueOpensWithTheKey() {
        let value = Data("v10".utf8) + Data(count: 12) + hex("cea7403d4d606b6e074ec5d3baf39d18" + "d0d1c8a799996bf0265b98b5d48ab919")
        #expect(WindowsBrowserSecrets.open(value, key: Data(count: 32)) == Data(count: 16))
        // A slice whose first index isn't 0.
        #expect(WindowsBrowserSecrets.open((Data([9, 9]) + value).dropFirst(2), key: Data(count: 32)) == Data(count: 16))
        #expect(WindowsBrowserSecrets.open(value, key: Data(repeating: 1, count: 32)) == nil)
        #expect(WindowsBrowserSecrets.open(value.prefix(30), key: Data(count: 32)) == nil)
    }

    /// Bound to its browser: never opened, whatever the key.
    @Test func aBoundValueIsLeftAlone() {
        let value = Data("v20".utf8) + Data(count: 12) + hex("cea7403d4d606b6e074ec5d3baf39d18" + "d0d1c8a799996bf0265b98b5d48ab919")
        #expect(WindowsBrowserSecrets.open(value, key: Data(count: 32)) == nil)
    }

    @Test func whatTheBrowserKeepsIsSaidPlainly() {
        #expect(KeptByBrowser().sentence(browser: "Chrome") == nil)
        #expect(KeptByBrowser(passwords: 12, cookies: 340).sentence(browser: "Chrome") == "Chrome keeps 12 passwords and 340 cookies to itself: no other app can open them.")
        #expect(KeptByBrowser(cookies: 1).sentence(browser: "Edge") == "Edge keeps 1 cookie to itself: no other app can open them.")
    }

    /// Every Chromium browser there has a key; Firefox and Zen don't.
    @Test func theBrowsersWithAKeyOnWindows() {
        let all = DesktopBrowsers.all(.windows, .init(home: "C:/Users/ada", config: "C:/Users/ada/AppData/Roaming", local: "C:/Users/ada/AppData/Local"))
        #expect(all.filter { $0.keyring == nil }.map(\.id) == ["firefox", "zen"])
        #expect(all.allSatisfy { $0.keyring == nil || $0.keyring == $0.name })
    }

    @Test func theWordsAreWindows() {
        #expect(DesktopWords.onThisComputer("macOS did not unlock Chrome's data.", .windows) == "Windows did not unlock Chrome's data.")
        #expect(DesktopWords.closeFirst("Chrome") == "Chrome is open and has its cookies locked. Close it, then try again.")
    }
}
