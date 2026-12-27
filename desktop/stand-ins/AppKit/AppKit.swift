// The few AppKit names the shared app files mention, for Windows and Linux. Same names, so those files stay as they are.
@_exported import Foundation

public final class NSEvent {
    public enum EventType: Sendable { case keyDown, keyUp, flagsChanged, leftMouseDown, rightMouseDown, otherMouseDown }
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
    /// The shell tells the agents' server itself that the person did something (Shell+Agents.swift).
    public let window: AnyObject? = nil
    public static func addLocalMonitorForEvents(matching: [EventType], handler: @escaping (NSEvent) -> NSEvent?) -> Any? { nil }
    public static func removeMonitor(_ monitor: Any) {}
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

/// The Mac's menu bar, which there is none of here.
public final class NSMenu {
    public var items: [NSMenuItem] = []
    public init() {}
}

public final class NSMenuItem {
    public var title = ""
    public var submenu: NSMenu?
    public var keyEquivalent = ""
    public var keyEquivalentModifierMask: NSEvent.ModifierFlags = []
    public init() {}
}

/// An image as its file's bytes.
public final class NSImage {
    public let data: Data
    /// Drawn in the ink of what it is on.
    public var isTemplate = false
    init() { data = Data() }
    public init?(data: Data) { self.data = data }
    public init?(contentsOf url: URL) {
        guard let data = try? Data(contentsOf: url), !data.isEmpty else { return nil }
        self.data = data
    }
    /// Apple's symbols, by name: only ever asked whether there is one, for names Arc took from the same list.
    public init?(systemSymbolName name: String, accessibilityDescription: String?) {
        guard !name.isEmpty else { return nil }
        data = Data()
    }
}

/// The app in front or not, told by the shell (Shared.became).
@MainActor
public final class NSApplication {
    public static let shared = NSApplication()
    public var isActive = false
    nonisolated public static let didBecomeActiveNotification = Notification.Name("NSApplicationDidBecomeActiveNotification")
    nonisolated public static let didResignActiveNotification = Notification.Name("NSApplicationDidResignActiveNotification")
}
@MainActor public var NSApp: NSApplication! { .shared }

/// The engine gives a page's own scale (devicePixelRatio): nothing here knows a screen's.
public struct NSScreen {
    public let backingScaleFactor: CGFloat
    public static let main: NSScreen? = nil
}

public final class NSWindow {
    public static let didBecomeKeyNotification = Notification.Name("NSWindowDidBecomeKeyNotification")
    /// Posted by the shell, as the engine says a window is covered or seen again.
    public static let didChangeOcclusionStateNotification = Notification.Name("NSWindowDidChangeOcclusionStateNotification")
}

/// The Mac's installed applications: none here.
public final class NSWorkspace: Sendable {
    public static let shared = NSWorkspace()
    public func urlForApplication(withBundleIdentifier: String) -> URL? { nil }
    public func icon(forFile: String) -> NSImage { NSImage() }
    /// Set by the shell: shows files in their folder.
    nonisolated(unsafe) public static var reveals: (([URL]) -> Void)?
    public func activateFileViewerSelecting(_ urls: [URL]) { Self.reveals?(urls) }
}

public struct CGEventType {
    public init?(rawValue: UInt32) {}
}

/// How long the person has touched nothing: the engine's last word on it, which each question asks for anew.
@MainActor
public enum CGEventSource {
    public enum State { case combinedSessionState }
    /// Set by the shell: asks the engine.
    public static var asks: (() -> Void)?
    private static var heard: (idle: TimeInterval, at: TimeInterval)?
    public static func told(idle: TimeInterval) { heard = (idle, ProcessInfo.processInfo.systemUptime) }
    public static func secondsSinceLastEventType(_ state: State, eventType: CGEventType) -> TimeInterval {
        asks?()
        guard let heard else { return 0 }
        return heard.idle + ProcessInfo.processInfo.systemUptime - heard.at
    }
}
