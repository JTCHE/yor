// The one thing the shared files ask IOKit: what names this computer (SettingsSyncService.hardwareUUID).
import Foundation
#if os(Windows)
import WinSDK
#endif

public typealias CFString = String
public typealias CFTypeRef = Any
public let kIOMainPortDefault: UInt32 = 0, kIOPlatformUUIDKey = "IOPlatformUUID"
public let kCFAllocatorDefault: Int? = nil

public struct Unmanaged<Value> {
    let value: Value
    public func takeRetainedValue() -> Value { value }
}

public func IOServiceMatching(_ name: String) -> String { name }
public func IOServiceGetMatchingService(_ port: UInt32, _ matching: String) -> UInt32 { 1 }
@discardableResult public func IOObjectRelease(_ service: UInt32) -> Int32 { 0 }

/// systemd's or D-Bus's machine id on Linux, Windows's MachineGuid: made once, when the system was installed.
public func IORegistryEntryCreateCFProperty(_ service: UInt32, _ key: String, _ allocator: Int?, _ options: UInt32) -> Unmanaged<CFTypeRef>? {
    #if os(Windows)
    var text = [WCHAR](repeating: 0, count: 64), size = DWORD(128)
    let found = "SOFTWARE\\Microsoft\\Cryptography".withCString(encodedAs: UTF16.self) { key in
        "MachineGuid".withCString(encodedAs: UTF16.self) { RegGetValueW(HKEY_LOCAL_MACHINE, key, $0, DWORD(RRF_RT_REG_SZ), nil, &text, &size) }
    }
    let id = found == ERROR_SUCCESS ? String(decoding: text.prefix { $0 != 0 }, as: UTF16.self) : ProcessInfo.processInfo.environment["COMPUTERNAME"]
    #else
    let id = ["/etc/machine-id", "/var/lib/dbus/machine-id"].lazy.compactMap { try? String(contentsOfFile: $0, encoding: .utf8) }
        .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.first { !$0.isEmpty }
    #endif
    return id.map { Unmanaged(value: $0) }
}
