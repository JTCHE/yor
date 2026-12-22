import Foundation

/// How Chromium's browsers keep passwords and cookies on Windows (os_crypt_win.cc): AES-256-GCM, with a key in the browser's
/// "Local State" that Windows protects for the person who is signed in. Asking Windows for it is the app's part.
public enum WindowsBrowserSecrets {
    public enum Kind: Equatable, Sendable {
        /// "v10", a nonce, the text and its tag, under the browser's key.
        case browserKey
        /// "v20": bound to the browser's own program, so that no other can read it. Cra doesn't try: the browser's own export does.
        case bound
        /// Protected by Windows alone, as before 2020: anything without a version, as Chromium takes it. Windows refuses what isn't.
        case person
    }

    public static func kind(of value: Data) -> Kind {
        switch value.prefix(3) {
        case Data("v10".utf8): .browserKey
        case Data("v20".utf8): .bound
        default: .person
        }
    }

    /// The browser's key as "Local State" has it, still protected by Windows; nil when there is none.
    public static func protectedKey(localState: Data) -> Data? {
        guard let all = (try? JSONSerialization.jsonObject(with: localState)) as? [String: Any], let crypt = all["os_crypt"] as? [String: Any],
              let text = crypt["encrypted_key"] as? String, let data = Data(base64Encoded: text), data.starts(with: Data("DPAPI".utf8)), data.count > 5 else { return nil }
        return Data(data.dropFirst(5))
    }

    /// A v10 value's text.
    public static func open(_ value: Data, key: Data) -> Data? {
        guard kind(of: value) == .browserKey, value.count >= 3 + 12 + 16 else { return nil }
        let rest = Data(value.dropFirst(3))
        return AES256GCM.open(Data(rest.dropFirst(12)), nonce: Data(rest.prefix(12)), key: key)
    }
}

/// What an import had to leave in the other browser, because only that browser can open it.
public struct KeptByBrowser: Equatable, Sendable {
    public var passwords: Int
    public var cookies: Int
    public init(passwords: Int = 0, cookies: Int = 0) { (self.passwords, self.cookies) = (passwords, cookies) }
    public var isEmpty: Bool { passwords == 0 && cookies == 0 }

    /// The import window's sentence about them; nil when everything came over.
    public func sentence(browser: String) -> String? {
        let kinds = [passwords > 0 ? L10n.plural("%lld passwords", one: "%lld password", passwords) : nil, cookies > 0 ? L10n.plural("%lld cookies", one: "%lld cookie", cookies) : nil].compactMap { $0 }
        return isEmpty ? nil : L10n.desktop("\(browser) keeps \(kinds.joined(separator: L10n.desktop(" and "))) to itself: no other app can open them.")
    }
}
