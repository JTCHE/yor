import Foundation
import Testing
@testable import CraCore
#if canImport(CoreGraphics)
import CoreGraphics
#endif

/// Little Windows and the video window under Sway, i3 and Hyprland (DesktopTiling.swift).
@Suite struct DesktopTilingTests {
    private typealias T = DesktopTiling
    private let little = DesktopTiling.Window(id: "7", kind: .little, natural: CGSize(width: 490, height: 329), pid: 12)
    private let picture = DesktopTiling.Window(id: "0xab", kind: .picture, natural: CGSize(width: 640, height: 360), pid: 12)

    @Test func whichDesktop() {
        #expect(T.manager([:]) == nil)
        #expect(T.manager(["XDG_CURRENT_DESKTOP": "ubuntu:GNOME"]) == nil && T.manager(["XDG_CURRENT_DESKTOP": "KDE"]) == nil)
        #expect(T.manager(["XDG_CURRENT_DESKTOP": "KDE", "SWAYSOCK": "/s"]) == nil, "started from a terminal of another desktop")
        #expect(T.manager(["XDG_CURRENT_DESKTOP": "sway", "SWAYSOCK": "/s", "I3SOCK": "/s"]) == .sway("/s"))
        #expect(T.manager(["SWAYSOCK": "/s"]) == .sway("/s"), "started from a console, with no name")
        #expect(T.manager(["XDG_CURRENT_DESKTOP": "i3", "I3SOCK": "/i"]) == .i3("/i"))
        #expect(T.manager(["XDG_CURRENT_DESKTOP": "Hyprland", "XDG_RUNTIME_DIR": "/run/user/1", "HYPRLAND_INSTANCE_SIGNATURE": "abc", "SWAYSOCK": "/s"]) == .hyprland("/run/user/1/hypr/abc"))
        #expect(T.manager(["XDG_CURRENT_DESKTOP": "niri"]) == .other)
        #expect(T.manager(["XDG_CURRENT_DESKTOP": "", "SWAYSOCK": ""]) == nil)
    }

    @Test func swaysMessages() throws {
        let data = T.message(2, "é")
        #expect(data.count == T.headLength + 2 && data.starts(with: Data("i3-ipc".utf8)))
        let head = try #require(T.head(data.prefix(T.headLength)))
        #expect(head.length == 2 && head.kind == 2)
        #expect(T.head(Data("nonsense-here!".utf8)) == nil && T.head(Data()) == nil)
        #expect(T.head(Data("i3-ipc".utf8) + Data(repeating: 0xff, count: 8)) == nil, "no answer is that long")
    }

    @Test func swaysEvents() {
        func event(_ change: String, _ about: String, geometry: String = #","geometry":{"x":0,"y":0,"width":490,"height":329}"#) -> T.Event? {
            T.event(sway: 0x8000_0003, Data(#"{"change":"\#(change)","container":{"id":7,"pid":12,\#(about),"rect":{"x":0,"y":0,"width":800,"height":900}\#(geometry),"nodes":[]}}"#.utf8))
        }
        #expect(event("new", #""app_id":"yor-little""#) == .opened(little))
        #expect(event("new", #""app_id":"yor""#) == nil, "a browser window has its column")
        #expect(event("new", #""app_id":null,"window_properties":{"class":"yor","instance":"yor-picture"}"#)
            == .opened(.init(id: "7", kind: .picture, natural: CGSize(width: 490, height: 329), pid: 12)), "under i3")
        #expect(event("focus", #""app_id":"foot""#) == .focused("7") && event("close", #""app_id":"yor-little""#) == .closed("7"))
        #expect(event("title", #""app_id":"yor-little""#) == nil)
        #expect(T.event(sway: 0x8000_0000, Data(#"{"change":"reload","current":null,"old":null}"#.utf8)) == .reloaded)
        #expect(T.event(sway: 0x8000_0000, Data(#"{"change":"focus"}"#.utf8)) == nil && T.event(sway: 0x8000_0003, Data("x".utf8)) == nil)
    }

    @Test func swaysTreeAndWorkspaces() {
        let tree = Data(#"""
        {"id":1,"rect":{"x":0,"y":0,"width":1600,"height":900},"nodes":[{"id":3,"focused":true,"rect":{"x":0,"y":30,"width":1600,"height":870}}],
         "floating_nodes":[{"id":7,"app_id":"yor-little","focused":false,"rect":{"x":1090,"y":50,"width":490,"height":329}}]}
        """#.utf8)
        #expect(T.frame(of: "7", sway: tree) == CGRect(x: 1090, y: 50, width: 490, height: 329) && T.frame(of: "8", sway: tree) == nil)
        #expect(T.focused(sway: tree) == "3")
        let workspaces = Data(#"[{"focused":false,"rect":{"x":0,"y":0,"width":1,"height":1}},{"focused":true,"rect":{"x":1600,"y":30,"width":1600,"height":870}}]"#.utf8)
        #expect(T.area(sway: workspaces) == CGRect(x: 1600, y: 30, width: 1600, height: 870) && T.area(sway: Data("[]".utf8)) == nil)
    }

    @Test func hyprlandsAnswers() {
        let opened = T.event(hyprland: "openwindow>>5647e4cd9980,1,yor-little,A page, with a comma")
        #expect(opened?.opened == "0x5647e4cd9980" && opened?.kind == .little)
        #expect(T.event(hyprland: "openwindow>>56,1,foot,yor-little") == nil && T.event(hyprland: "closewindow>>56") == nil && T.event(hyprland: "openwindow>>") == nil)
        let clients = Data(#"[{"address":"0x1","class":"foot","at":[0,0],"size":[9,9],"pid":3},{"address":"0xab","class":"yor-picture","at":[5,6],"size":[640,360],"pid":12}]"#.utf8)
        let found = T.windows(hyprland: clients)
        #expect(found.map(\.window) == [picture] && found.first?.frame == CGRect(x: 5, y: 6, width: 640, height: 360))
        func monitor(_ more: String) -> Data { Data(#"[{"x":0,"y":0,"width":9,"height":9,"scale":1,"reserved":[0,0,0,0],"focused":false},{"x":100,"y":0,"width":1280,"height":720,"reserved":[0,49,0,0],"focused":true,\#(more)}]"#.utf8) }
        #expect(T.area(hyprland: monitor(#""scale":2,"transform":0"#)) == CGRect(x: 100, y: 49, width: 640, height: 311))
        #expect(T.area(hyprland: monitor(#""scale":1,"transform":1"#)) == CGRect(x: 100, y: 49, width: 720, height: 1231), "a screen on its side")
    }

    @Test func whatIsAsked() {
        let frame = CGRect(x: 1090.4, y: 50, width: 490, height: 329)
        #expect(T.place(little, at: frame, arrives: true, .sway("")).map(\.ask)
            == ["[con_id=7] floating enable, border none", "[con_id=7] resize set width 490 px height 329 px, move absolute position 1090 px 50 px"])
        #expect(T.place(little, at: frame, arrives: false, .i3("")).count == 1, "one the person tiled since stays so")
        let hyprland = T.place(picture, at: frame, arrives: true, .hyprland(""))
        #expect(hyprland.first?.ask == "dispatch hl.dsp.window.float({action='on',window='address:0xab'})" && hyprland.first?.older == "dispatch setfloating address:0xab")
        #expect(hyprland.last?.ask == "dispatch hl.dsp.window.move({x=1090,y=50,window='address:0xab'})" && hyprland.last?.older == "dispatch movewindowpixel exact 1090 50,address:0xab")
        #expect(T.place(little, at: frame, arrives: true, .other).isEmpty && T.rules(.i3("")).isEmpty && T.rules(.other).isEmpty)
        #expect(T.rules(.sway("")).contains(#"no_focus [app_id="^yor-picture$"]"#) && T.rules(.hyprland("")).allSatisfy { $0.hasPrefix("eval ") })
    }

    @Test func settingsAreInTheMiddle() {
        let area = CGRect(x: 0, y: 30, width: 1600, height: 870)
        #expect(T.settings(CGSize(width: 800, height: 600), in: area) == CGRect(x: 400, y: 165, width: 800, height: 600))
        #expect(T.settings(CGSize(width: 1800, height: 600), in: area).width == 1600)
    }

    @Test func thePicturesCorner() {
        let area = CGRect(x: 0, y: 30, width: 1600, height: 870)
        #expect(T.picture(picture.natural, in: area) == CGRect(x: 950, y: 40, width: 640, height: 360))
        let small = T.picture(CGSize(width: 1600, height: 900), in: CGRect(x: 0, y: 0, width: 820, height: 900))
        #expect(small == CGRect(x: 10, y: 10, width: 800, height: 450), "never wider than the screen")
        #expect(T.isThere(CGRect(x: 1, y: 0, width: 9, height: 9), CGRect(x: 0, y: 0, width: 9, height: 9)))
        #expect(!T.isThere(CGRect(x: 0, y: 0, width: 5, height: 9), CGRect(x: 0, y: 0, width: 9, height: 9)))
    }
}
