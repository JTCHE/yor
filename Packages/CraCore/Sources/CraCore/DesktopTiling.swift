#if canImport(CoreGraphics)
import CoreGraphics
#endif
import Foundation

/// A Little Window, the video window and Settings on a Linux desktop that lays every window out itself: they would take a column each.
/// They get a name of their own there, which a person's rules can tell from a browser window's, and Sway, i3 and Hyprland are
/// asked to let them float in their corner. The app does the asking (desktop/shell/Tiling.swift).
/// The cases to cover were first worked out by Sylvain Reynaud's yor-sway (github.com/sylvain-reynaud/yor).
public enum DesktopTiling {
    public enum Manager: Equatable, Sendable {
        /// Sway and i3 share a language and a way to be asked: the socket's path.
        case sway(String), i3(String)
        /// Its folder of sockets.
        case hyprland(String)
        /// Asked nothing: the person's own rules know the names.
        case other
    }
    public enum Kind: String, Sendable {
        case little = "yor-little", picture = "yor-picture"
        /// Settings, the import and the first launch.
        case settings = "yor-settings"
        public init?(name: String) { self.init(rawValue: name) }
    }

    /// Desktops where windows float and a program is known by one name: another would have no icon in their dock.
    static let floating: Set<String> = ["gnome", "gnome-classic", "gnome-flashback", "ubuntu", "unity", "kde", "xfce", "x-cinnamon", "cinnamon", "mate", "budgie", "pantheon",
                                        "lxqt", "lxde", "cosmic", "deepin", "dde", "enlightenment", "ukui", "openbox", "icewm", "weston", "labwc"]

    /// nil: a desktop whose windows float.
    public static func manager(_ environment: [String: String]) -> Manager? {
        func value(_ name: String) -> String? { environment[name].flatMap { $0.isEmpty ? nil : $0 } }
        let desktops = (value("XDG_CURRENT_DESKTOP") ?? "").lowercased().split(separator: ":").map(String.init)
        // A desktop started from a terminal of another keeps the other's variables: its own name comes first.
        if desktops.contains(where: floating.contains) { return nil }
        let hyprland = value("HYPRLAND_INSTANCE_SIGNATURE").map { Manager.hyprland("\(value("XDG_RUNTIME_DIR") ?? "/tmp")/hypr/\($0)") }
        if desktops.contains("hyprland"), let hyprland { return hyprland }
        if desktops.contains("i3"), let path = value("I3SOCK") { return .i3(path) }
        if let path = value("SWAYSOCK") { return .sway(path) }
        if let path = value("I3SOCK") { return .i3(path) }
        return hyprland ?? (desktops.isEmpty ? nil : .other)
    }

    /// A window as the desktop tells it.
    public struct Window: Equatable, Sendable {
        /// Sway's and i3's number, or Hyprland's address with its 0x.
        public var id: String
        public var kind: Kind
        /// The size it asked for.
        public var natural: CGSize
        /// nil: not told (i3).
        public var pid: Int?
        public init(id: String, kind: Kind, natural: CGSize, pid: Int?) { (self.id, self.kind, self.natural, self.pid) = (id, kind, natural, pid) }
    }

    // MARK: Sway and i3

    /// Their messages: "i3-ipc", the length and the kind, in the computer's own byte order, then the text.
    public static func message(_ kind: UInt32, _ text: String) -> Data {
        var data = Data("i3-ipc".utf8)
        for n in [UInt32(text.utf8.count), kind] { withUnsafeBytes(of: n) { data.append(contentsOf: $0) } }
        return data + Data(text.utf8)
    }
    public static let headLength = 14
    /// What follows an answer's head; nil when it is none.
    public static func head(_ data: Data) -> (length: Int, kind: UInt32)? {
        let bytes = [UInt8](data)
        guard bytes.count == headLength, bytes.starts(with: "i3-ipc".utf8) else { return nil }
        func number(_ at: Int) -> UInt32 { bytes[at ..< at + 4].withUnsafeBytes { $0.loadUnaligned(as: UInt32.self) } }
        let length = Int(number(6))
        return length <= 1 << 26 ? (length, number(10)) : nil
    }

    private struct Rect: Decodable {
        var x, y, width, height: Double
        var frame: CGRect { CGRect(x: x, y: y, width: width, height: height) }
    }
    private struct Node: Decodable {
        struct Properties: Decodable { var instance: String? }
        var id: Int
        var pid: Int?
        var app_id: String?
        var window_properties: Properties?
        var rect: Rect
        var geometry: Rect?
        var focused: Bool?
        var nodes, floating_nodes: [Node]?

        var window: Window? {
            guard let kind = (app_id ?? window_properties?.instance).flatMap(Kind.init(name:)) else { return nil }
            return Window(id: String(id), kind: kind, natural: (geometry ?? rect).frame.size, pid: pid)
        }
        var all: [Node] { [self] + ((nodes ?? []) + (floating_nodes ?? [])).flatMap(\.all) }
    }
    private struct WindowEvent: Decodable { var change: String; var container: Node }

    public enum Event: Equatable, Sendable {
        case opened(Window)
        case focused(String)
        case closed(String)
        /// Its configuration was read again: rules made since are gone.
        case reloaded
    }
    /// `kind`: the message's, as in its head.
    public static func event(sway kind: UInt32, _ data: Data) -> Event? {
        if kind == 0x8000_0000 {
            struct Workspace: Decodable { var change: String }
            return (try? JSONDecoder().decode(Workspace.self, from: data))?.change == "reload" ? .reloaded : nil
        }
        guard kind == 0x8000_0003, let told = try? JSONDecoder().decode(WindowEvent.self, from: data) else { return nil }
        switch told.change {
        case "new": return told.container.window.map(Event.opened)
        case "focus": return .focused(String(told.container.id))
        case "close": return .closed(String(told.container.id))
        default: return nil
        }
    }

    /// The part of the screen in use its bars leave, from the list of workspaces.
    public static func area(sway workspaces: Data) -> CGRect? {
        struct Workspace: Decodable { var focused: Bool; var rect: Rect }
        return (try? JSONDecoder().decode([Workspace].self, from: workspaces))?.first(where: \.focused)?.rect.frame
    }
    /// Where a window is, from the whole tree.
    public static func frame(of id: String, sway tree: Data) -> CGRect? {
        (try? JSONDecoder().decode(Node.self, from: tree))?.all.first { String($0.id) == id }?.rect.frame
    }
    public static func focused(sway tree: Data) -> String? {
        (try? JSONDecoder().decode(Node.self, from: tree))?.all.first { $0.focused == true }.map { String($0.id) }
    }

    // MARK: Hyprland

    /// A line of its second socket. The window's own place and size come from its list (`windows(hyprland:)`).
    public static func event(hyprland line: String) -> (opened: String, kind: Kind)? {
        guard line.hasPrefix("openwindow>>") else { return nil }
        let parts = line.dropFirst(12).split(separator: ",", maxSplits: 3, omittingEmptySubsequences: false)
        return parts.count > 2 ? Kind(name: String(parts[2])).map { ("0x\(parts[0])", $0) } : nil
    }
    public static func windows(hyprland clients: Data) -> [(window: Window, frame: CGRect)] {
        struct Client: Decodable { var address: String; var `class`: String; var at, size: [Double]; var pid: Int }
        return ((try? JSONDecoder().decode([Client].self, from: clients)) ?? []).compactMap { c in
            guard let kind = Kind(name: c.class), c.at.count == 2, c.size.count == 2 else { return nil }
            let size = CGSize(width: c.size[0], height: c.size[1])
            return (Window(id: c.address, kind: kind, natural: size, pid: c.pid), CGRect(origin: CGPoint(x: c.at[0], y: c.at[1]), size: size))
        }
    }
    public static func area(hyprland monitors: Data) -> CGRect? {
        struct Monitor: Decodable { var x, y, width, height, scale: Double; var reserved: [Double]; var focused: Bool; var transform: Int? }
        guard let m = (try? JSONDecoder().decode([Monitor].self, from: monitors))?.first(where: \.focused), m.scale > 0, m.reserved.count == 4 else { return nil }
        // Its size is the picture's, before a turned screen's quarter turn.
        let turned = (m.transform ?? 0) % 2 == 1, width = (turned ? m.height : m.width) / m.scale, height = (turned ? m.width : m.height) / m.scale
        // Left, top, right, bottom.
        return CGRect(x: m.x + m.reserved[0], y: m.y + m.reserved[1], width: width - m.reserved[0] - m.reserved[2], height: height - m.reserved[1] - m.reserved[3])
    }

    // MARK: What is asked

    /// Before any opens, so that none is seen in a column first. i3 takes no rule while it runs.
    public static func rules(_ manager: Manager) -> [String] {
        switch manager {
        case .sway: ["for_window [app_id=\"^yor-(little|picture|settings)$\"] floating enable, border none", "for_window [app_id=\"^yor-picture$\"] sticky enable",
                     "no_focus [app_id=\"^yor-picture$\"]"]
        case .hyprland: ["eval hl.window_rule({match={class='^yor-(little|picture|settings)$'},float=true})",
                         "eval hl.window_rule({match={class='^yor-picture$'},pin=true,no_initial_focus=true})"]
        case .i3, .other: []
        }
    }
    /// The same for a Hyprland whose configuration isn't Lua, which knows none of the above: before 0.53, then since.
    public static let olderRules = ["keyword windowrulev2 float,class:^(yor-little|yor-picture|yor-settings)$", "keyword windowrulev2 pin,class:^(yor-picture)$",
                                    "keyword windowrulev2 noinitialfocus,class:^(yor-picture)$",
                                    "keyword windowrule match:class ^(yor-little|yor-picture|yor-settings)$, float on", "keyword windowrule match:class ^(yor-picture)$, pin on",
                                    "keyword windowrule match:class ^(yor-picture)$, no_initial_focus on"]

    /// `frame`'s whole points.
    private static func numbers(_ frame: CGRect) -> (x: Int, y: Int, w: Int, h: Int) {
        (Int(frame.minX.rounded()), Int(frame.minY.rounded()), Int(frame.width.rounded()), Int(frame.height.rounded()))
    }
    /// Each with what an older Hyprland is asked when it doesn't take it. `arrives`: its first time.
    public static func place(_ window: Window, at frame: CGRect, arrives: Bool, _ manager: Manager) -> [(ask: String, older: String?)] {
        let (x, y, w, h) = numbers(frame), id = window.id
        switch manager {
        case .sway, .i3:
            let floats = arrives ? ["[con_id=\(id)] floating enable, border none\(window.kind == .picture ? ", sticky enable" : "")"] : []
            return (floats + ["[con_id=\(id)] resize set width \(w) px height \(h) px, move absolute position \(x) px \(y) px"]).map { ($0, nil) }
        case .hyprland:
            let at = "window='address:\(id)'"
            // Pinning again would undo it, so that is the rule's alone; one it can't float it can't pin.
            return (arrives ? [("dispatch hl.dsp.window.float({action='on',\(at)})", "dispatch setfloating address:\(id)")] : [])
                + [("dispatch hl.dsp.window.resize({x=\(w),y=\(h),\(at)})", "dispatch resizewindowpixel exact \(w) \(h),address:\(id)"),
                   ("dispatch hl.dsp.window.move({x=\(x),y=\(y),\(at)})", "dispatch movewindowpixel exact \(x) \(y),address:\(id)")]
        case .other: return []
        }
    }
    /// The keyboard goes back to the window it was in; `from` has it.
    public static func focus(_ id: String) -> String { "[con_id=\(id)] focus" }

    /// The video window's corner, at the size it asked for (picture_layout.h): Arc's top right one.
    public static func picture(_ natural: CGSize, in area: CGRect) -> CGRect {
        let scale = min(1, (area.width - 20) / max(1, natural.width), (area.height - 20) / max(1, natural.height))
        let size = CGSize(width: (natural.width * scale).rounded(), height: (natural.height * scale).rounded())
        return CGRect(origin: CGPoint(x: area.maxX - 10 - size.width, y: area.minY + 10), size: size)
    }
    /// Settings': the middle.
    public static func settings(_ natural: CGSize, in area: CGRect) -> CGRect {
        let size = CGSize(width: min(natural.width, area.width), height: min(natural.height, area.height))
        return CGRect(origin: CGPoint(x: (area.midX - size.width / 2).rounded(), y: (area.midY - size.height / 2).rounded()), size: size)
    }
    /// A window may still answer an earlier size after it was given its own.
    public static func isThere(_ now: CGRect, _ wanted: CGRect) -> Bool {
        abs(now.minX - wanted.minX) <= 1 && abs(now.minY - wanted.minY) <= 1 && abs(now.width - wanted.width) <= 1 && abs(now.height - wanted.height) <= 1
    }
}
