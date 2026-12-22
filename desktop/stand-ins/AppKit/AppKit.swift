// The few AppKit names the shared app files mention, for Windows and Linux. Same names, so those files stay as they are.
@_exported import Foundation

public final class NSEvent {
    public enum EventType: Sendable { case keyDown, keyUp, flagsChanged }
    public struct ModifierFlags: OptionSet, Sendable, Hashable {
        public let rawValue: UInt
        public init(rawValue: UInt) { self.rawValue = rawValue }
        // AppKit's bits: keybindings.json holds them.
        public static let capsLock = ModifierFlags(rawValue: 1 << 16)
        public static let shift = ModifierFlags(rawValue: 1 << 17)
        public static let control = ModifierFlags(rawValue: 1 << 18)
        public static let option = ModifierFlags(rawValue: 1 << 19)
        public static let command = ModifierFlags(rawValue: 1 << 20)
        public static let numericPad = ModifierFlags(rawValue: 1 << 21)
        public static let help = ModifierFlags(rawValue: 1 << 22)
        public static let function = ModifierFlags(rawValue: 1 << 23)
        public static let deviceIndependentFlagsMask = ModifierFlags(rawValue: 0xffff_0000)
    }
    /// The pointer on screen, set by the shell (Shell.pointer).
    nonisolated(unsafe) public static var mouseLocation = CGPoint.zero

    public let type: EventType
    public let charactersIgnoringModifiers: String?
    public let keyCode: UInt16
    public let modifierFlags: ModifierFlags

    public init(type: EventType, charactersIgnoringModifiers: String?, keyCode: UInt16, modifierFlags: ModifierFlags) {
        self.type = type
        self.charactersIgnoringModifiers = charactersIgnoringModifiers
        self.keyCode = keyCode
        self.modifierFlags = modifierFlags
    }
}

public final class NSMenuItem {
    public var keyEquivalent = ""
    public var keyEquivalentModifierMask: NSEvent.ModifierFlags = []
    public init() {}
}

/// An image as its file's bytes.
public final class NSImage {
    public let data: Data
    public init?(data: Data) { self.data = data }
    /// Apple's symbols, by name: only ever asked whether there is one, for names Arc took from the same list.
    public init?(systemSymbolName name: String, accessibilityDescription: String?) {
        guard !name.isEmpty else { return nil }
        data = Data()
    }
}

/// The Mac's installed applications: none here.
public final class NSWorkspace: Sendable {
    public static let shared = NSWorkspace()
    public func urlForApplication(withBundleIdentifier: String) -> URL? { nil }
}
