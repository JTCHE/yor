#if !canImport(Darwin)
import CryptoKit
import Foundation

/// How Chromium's browsers encrypt passwords and cookies on Linux (os_crypt_linux.cc): AES-128-CBC with a key made from a
/// fixed word (v10) or from the secret the browser keeps in the person's keyring (v11). `CredentialImport.swift` has the Mac's.
enum ChromiumCrypto {
    /// Both keys, one after the other: a profile can hold rows of either.
    static func key(fromSecret secret: String) -> Data { derived("peanuts") + derived(secret) }

    private static func derived(_ word: String) -> Data {
        // PBKDF2-HMAC-SHA1, one round, one block, 16 bytes of it.
        Data(hmac(Data(word.utf8), Data("saltysalt".utf8) + [0, 0, 0, 1]).prefix(16))
    }

    private static func hmac(_ key: Data, _ message: Data) -> [UInt8] {
        var block = key.count > 64 ? Insecure.SHA1.hash(data: key) : [UInt8](key)
        block += [UInt8](repeating: 0, count: 64 - block.count)
        let inner = Insecure.SHA1.hash(data: Data(block.map { $0 ^ 0x36 }) + message)
        return Insecure.SHA1.hash(data: Data(block.map { $0 ^ 0x5c } + inner))
    }

    static func decrypt(_ blob: Data, key: Data) -> Data? {
        let blob = Data(blob)
        guard key.count == 32, blob.count > 3, (blob.count - 3) % 16 == 0 else { return nil }
        let half: Data
        switch blob.prefix(3) {
        case Data("v10".utf8): half = key.prefix(16)
        case Data("v11".utf8): half = key.suffix(16)
        default: return nil
        }
        // A browser that found no keyring once wrote v11 rows with the key of an empty secret.
        for candidate in [half, derived("")] {
            let plain = AES128(key: [UInt8](candidate)).decryptCBC([UInt8](blob.dropFirst(3)), iv: [UInt8](repeating: 0x20, count: 16))
            guard let n = plain.last.map(Int.init), (1...16).contains(n), plain.suffix(n).allSatisfy({ Int($0) == n }) else { continue }
            return Data(plain.dropLast(n))
        }
        return nil
    }

    static func hostDigest(_ host: String) -> Data { Data(SHA256.hash(data: Data(host.utf8))) }

    /// The secret in the person's keyring, which may ask for its password: off the main thread. "" without a keyring or a
    /// secret in it, when every row is v10.
    static func keychainSecret(service: String, account: String) -> String? {
        if let test = ProcessInfo.processInfo.environment["CRA_IMPORT_KEYRING"] { return test }
        #if os(Linux)
        switch Keyring.secret(application: account) {
        case .found(let secret): return secret
        case .refused: return nil
        case .none: return Keyring.wallet(entry: service, folder: service.replacingOccurrences(of: "Safe Storage", with: "Keys")) ?? ""
        }
        #else
        return nil
        #endif
    }
}

#if os(Linux)
import Glibc

/// The desktop's keyrings, as Chromium asks them: the Secret Service (GNOME and most others) by libsecret, and KDE's wallet.
enum Keyring {
    enum Answer { case found(String), none, refused }

    /// libsecret's SecretSchema: a name, flags, and 32 attributes (name, type), then room it keeps for itself.
    private static let schemaSize = 8 + 8 + 32 * 16 + 8 * 8

    static func secret(application: String) -> Answer {
        guard let library = dlopen("libsecret-1.so.0", RTLD_NOW), let glib = dlopen("libglib-2.0.so.0", RTLD_NOW) else { return .none }
        typealias Raw = UnsafeMutableRawPointer
        func call<T>(_ name: String, in handle: Raw, as: T.Type) -> T? { dlsym(handle, name).map { unsafeBitCast($0, to: T.self) } }
        guard let lookup = call("secret_password_lookupv_sync", in: library,
                                as: (@convention(c) (Raw, Raw, Raw?, UnsafeMutablePointer<Raw?>) -> UnsafeMutablePointer<CChar>?).self),
              let free = call("secret_password_free", in: library, as: (@convention(c) (UnsafeMutablePointer<CChar>) -> Void).self),
              let freeError = call("g_error_free", in: glib, as: (@convention(c) (Raw) -> Void).self),
              let table = call("g_hash_table_new", in: glib, as: (@convention(c) (Raw?, Raw?) -> Raw).self),
              let insert = call("g_hash_table_insert", in: glib, as: (@convention(c) (Raw, Raw, Raw) -> Int32).self),
              let drop = call("g_hash_table_unref", in: glib, as: (@convention(c) (Raw) -> Void).self),
              let hash = dlsym(glib, "g_str_hash"), let equal = dlsym(glib, "g_str_equal") else { return .none }
        let schema = Raw.allocate(byteCount: schemaSize, alignment: 8)
        schema.initializeMemory(as: UInt8.self, repeating: 0, count: schemaSize)
        let name = strdup("chrome_libsecret_os_crypt_password_v2")!, attribute = strdup("application")!, value = strdup(application)!
        defer { schema.deallocate(); [name, attribute, value].forEach { Glibc.free($0) } }
        schema.storeBytes(of: name, as: UnsafeMutablePointer<CChar>.self)
        schema.storeBytes(of: 2, toByteOffset: 8, as: Int32.self)   // SECRET_SCHEMA_DONT_MATCH_NAME
        schema.storeBytes(of: attribute, toByteOffset: 16, as: UnsafeMutablePointer<CChar>.self)
        let attributes = table(hash, equal)
        defer { drop(attributes) }
        _ = insert(attributes, attribute, value)
        var error: Raw?
        guard let found = lookup(schema, attributes, nil, &error) else {
            guard let error else { return .none }
            // GError: a domain, then a code. No service at all isn't a refusal.
            let code = error.load(fromByteOffset: 4, as: Int32.self)
            freeError(error)
            CraLog.note("import: the keyring answered error \(code)")
            return code == 2 ? .refused : .none   // SECRET_ERROR_IS_LOCKED
        }
        defer { free(found) }
        return .found(String(cString: found))
    }

    /// KDE's own tool; nil without it, or without the entry.
    static func wallet(entry: String, folder: String) -> String? {
        let path = (ProcessInfo.processInfo.environment["PATH"] ?? "/usr/bin").split(separator: ":").map { "\($0)/kwallet-query" }
        guard let tool = path.first(where: { access($0, X_OK) == 0 }) else { return nil }
        let run = Process(), out = Pipe()
        run.executableURL = URL(fileURLWithPath: tool)
        run.arguments = ["-r", entry, "-f", folder, "kdewallet"]
        (run.standardOutput, run.standardError) = (out, FileHandle.nullDevice)
        guard (try? run.run()) != nil else { return nil }
        let data = out.fileHandleForReading.readDataToEndOfFile()
        run.waitUntilExit()
        let text = String(decoding: data, as: UTF8.self).trimmingCharacters(in: .newlines)
        return run.terminationStatus == 0 && !text.isEmpty && !text.hasPrefix("Failed to read entry") ? text : nil
    }
}
#endif

/// AES with a 128-bit key (FIPS 197), decrypting alone.
struct AES128 {
    private let rounds: [[UInt8]]
    private static let box: (forward: [UInt8], back: [UInt8]) = {
        var forward = [UInt8](repeating: 0, count: 256), back = forward
        var p: UInt8 = 1, q: UInt8 = 1
        repeat {
            p = p ^ p << 1 ^ (p & 0x80 != 0 ? 0x1b : 0)
            q ^= q << 1; q ^= q << 2; q ^= q << 4
            if q & 0x80 != 0 { q ^= 0x09 }
            func turned(_ n: UInt8) -> UInt8 { q << n | q >> (8 - n) }
            let s = q ^ turned(1) ^ turned(2) ^ turned(3) ^ turned(4) ^ 0x63
            forward[Int(p)] = s
            back[Int(s)] = p
        } while p != 1
        forward[0] = 0x63
        back[0x63] = 0
        return (forward, back)
    }()
    private static func times(_ a: UInt8, _ b: UInt8) -> UInt8 {
        var (a, b, out) = (a, b, UInt8(0))
        while b != 0 {
            if b & 1 != 0 { out ^= a }
            a = a << 1 ^ (a & 0x80 != 0 ? 0x1b : 0)
            b >>= 1
        }
        return out
    }
    private static let mix: [[UInt8]] = [14, 11, 13, 9].map { n in (0..<256).map { times(UInt8($0), n) } }

    init(key: [UInt8]) {
        var words = (0..<4).map { Array(key[$0 * 4..<$0 * 4 + 4]) }
        var constant: UInt8 = 1
        for i in 4..<44 {
            var word = words[i - 1]
            if i % 4 == 0 {
                word = [word[1], word[2], word[3], word[0]].map { Self.box.forward[Int($0)] }
                word[0] ^= constant
                constant = Self.times(constant, 2)
            }
            words.append(zip(words[i - 4], word).map { $0 ^ $1 })
        }
        rounds = (0..<11).map { r in words[r * 4..<r * 4 + 4].flatMap { $0 } }
    }

    private func decrypt(_ block: ArraySlice<UInt8>) -> [UInt8] {
        var s = zip(block, rounds[10]).map { $0 ^ $1 }
        for round in (0..<10).reversed() {
            var next = [UInt8](repeating: 0, count: 16)
            for column in 0..<4 { for row in 0..<4 { next[(column + row) % 4 * 4 + row] = Self.box.back[Int(s[column * 4 + row])] } }
            s = zip(next, rounds[round]).map { $0 ^ $1 }
            guard round > 0 else { break }
            for c in stride(from: 0, to: 16, by: 4) {
                let v = (0..<4).map { Int(s[c + $0]) }
                for row in 0..<4 { s[c + row] = Self.mix[0][v[row]] ^ Self.mix[1][v[(row + 1) % 4]] ^ Self.mix[2][v[(row + 2) % 4]] ^ Self.mix[3][v[(row + 3) % 4]] }
            }
        }
        return s
    }

    func decryptCBC(_ data: [UInt8], iv: [UInt8]) -> [UInt8] {
        var out: [UInt8] = [], before = iv
        out.reserveCapacity(data.count)
        for start in stride(from: 0, to: data.count - data.count % 16, by: 16) {
            let block = data[start..<start + 16]
            out += zip(decrypt(block), before).map { $0 ^ $1 }
            before = Array(block)
        }
        return out
    }
}
#endif
