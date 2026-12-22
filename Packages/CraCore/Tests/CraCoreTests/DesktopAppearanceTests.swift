import Foundation
import Testing
@testable import CraCore

@Suite struct DesktopAppearanceTests {
    private func look(_ change: (inout AppSettings) -> Void, fullScreen: Bool = false, sidebarShown: Bool = true) -> DesktopAppearance? {
        var settings = AppSettings()
        change(&settings)
        return .of(settings, fullScreen: fullScreen, sidebarShown: sidebarShown)
    }

    @Test func arcsOwnSaysNothing() { #expect(look { _ in } == nil) }

    /// Every variable it may change is one look.css has, at the same start.
    @Test func changesWhatTheLookHas() {
        for (name, value) in DesktopAppearance.variables(.arc, margin: PageMargin.arc, corner: DesktopAppearance.cardRadius) {
            #expect(DesktopLook.css.contains("  --\(name): \(Int(value))px;\n"), "\(name)")
        }
    }

    @Test func sizesFollowTheSliders() throws {
        let css = try #require(look { $0.tabHeight = 32; $0.tabTextSize = 16; $0.cornerRoundness = 50 }?.css)
        let size = TabSize(height: 32, text: 16, roundness: CornerRoundness(percent: 50))
        #expect(css["rowHeight"] == 32 && css["titleSize"] == 16 && css["tileFavicon"] == 18 && css["spaceNameSize"] == 15)
        #expect(css["tabFillCorner"] == Double(size.tabFillCorner) && css["tileHeight"] == Double(size.tileHeight) && css["tileCorner"] == 6)
        #expect(css["cardCorner"] == 5 && css["cardInnerCorner"] == 2 && css["fieldCorner"] == 6 && css["contentCornerRadius"] == 3)
        #expect(css["contentInset"] == nil)
    }

    /// PageMargin and CardFill: a thin margin, none, and none with the corners kept.
    @Test func thePageStandsAsFarInAsAsked() throws {
        let thin = try #require(look { $0.pageMargin = 1 })
        #expect(thin.margin == 1 && thin.corner == 7 && thin.fills == nil && thin.css == ["contentInset": 1, "contentCornerRadius": 7])
        let edge = try #require(look { $0.edgeToEdgeContent = true })
        #expect(edge.margin == 0 && edge.corner == 0 && edge.fills == true)
        #expect(look { $0.edgeToEdgeContent = true; $0.edgeToEdgeRoundedCorners = true }?.corner == 6)
    }

    /// #315: full screen keeps the inset beside the sidebar, and the page fills the screen without it.
    @Test func fullScreenWithoutTheSidebarIsThePageAlone() throws {
        #expect(look({ _ in }, fullScreen: true) == nil)
        let alone = try #require(look({ _ in }, fullScreen: true, sidebarShown: false))
        #expect(alone.margin == 0 && alone.corner == 0 && alone.fills == true)
        #expect(look({ _ in }, sidebarShown: false) == nil)
    }

    @Test func theOpenTabGlowsAsOnTheMac() throws {
        let full = try #require(look { $0.selectedTabGlow = .full }?.glow), soft = try #require(look { $0.selectedTabGlow = .soft }?.glow)
        #expect(full.dark.fill == "#12121280" && full.dark.blur == 30 && full.light.blur == 25 && full.dark.drop == 0.5)
        #expect(soft.dark.blur == 18 && soft.dark.glow != full.dark.glow && soft.dark.fill == full.dark.fill)
    }

    @Test func fadesWhatIsAskedAndNotLoaded() {
        var settings = AppSettings()
        #expect(!DesktopFade.isOn(settings) && !DesktopFade.tab(settings, favorite: false, pinned: true, awake: false, open: false))
        settings.fadeUnloadedPinnedTabs = true
        #expect(DesktopFade.isOn(settings) && DesktopFade.tab(settings, favorite: false, pinned: true, awake: false, open: false))
        #expect(!DesktopFade.tab(settings, favorite: false, pinned: true, awake: true, open: false) && !DesktopFade.tab(settings, favorite: false, pinned: true, awake: false, open: true))
        #expect(!DesktopFade.tab(settings, favorite: false, pinned: false, awake: false, open: false) && !DesktopFade.tab(settings, favorite: true, pinned: true, awake: false, open: false))
        #expect(DesktopFade.folder(settings, pinned: true, tabs: [(false, false)]) && !DesktopFade.folder(settings, pinned: true, tabs: [(false, false), (true, false)]))
        settings.fadeUnloadedFavorites = true
        #expect(DesktopFade.tab(settings, favorite: true, pinned: true, awake: false, open: false))
    }

    /// The dock's cells and the favorites' grid, written for the interface's (desktop/ui/src/dock.ts, favorites.ts).
    @Test func theInterfaceFitsAsCraCore() throws {
        var dock: [[String: Any]] = [], tiles: [[Double]] = []
        for (count, room) in [(1, 217), (5, 217), (12, 217), (22, 217), (4, 90), (8, 90), (9, 90), (12, 90)] as [(Int, CGFloat)] {
            for narrow in [false, true] {
                let widths = SpaceDock.widths(count: count, open: 1, room: room, narrow: narrow).map(Double.init)
                dock.append(["count": count, "room": Double(room), "narrow": narrow, "squeezed": SpaceDock.isSqueezed(count: count, room: room, narrow: narrow), "widths": widths, "icon": Double(SpaceDock.iconSize(cellWidth: CGFloat(widths.last!)))])
            }
        }
        for (count, width, most) in [(4, 184, 4), (8, 184, 4), (3, 130, 4), (6, 300, 6)] as [(Int, CGFloat, Int)] {
            for narrow in [false, true] {
                for tall in [40.0, 28, 44] {
                    let size = TabSize(height: tall, text: tall == 44 ? 16 : 14, narrow: narrow, favoritesPerRow: most), grid = FavoritesLayout(count: count, width: width, size: size)
                    tiles.append([Double(count), Double(width), Double(most), narrow ? 1 : 0, Double(size.tileHeight), Double(grid.columns), Double(grid.spacing), Double(grid.rowHeight)])
                }
            }
        }
        try Self.written("fit-samples.json", ["dock": dock, "tiles": tiles])
    }

    private static func written(_ name: String, _ samples: Any) throws {
        let json = String(decoding: try JSONSerialization.data(withJSONObject: samples, options: [.sortedKeys]), as: UTF8.self) + "\n"
        let root = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let file = root.appending(path: "desktop/ui/test/\(name)")
        if ProcessInfo.processInfo.environment["CRA_UPDATE_LOOK"] != nil { try json.write(to: file, atomically: true, encoding: .utf8) }
        #expect(try String(contentsOf: file, encoding: .utf8) == json)
    }

    /// What an icon's colours are, written for the interface's port of FavoriteSelectionTint, FavoriteRim and FavoriteFill (desktop/ui/src/tints.ts).
    @Test func theInterfaceTintsAsCraCore() throws {
        func picture(_ side: Int, _ at: (Int, Int) -> [UInt8]) -> [UInt8] { (0..<side * side).flatMap { at($0 % side, $0 / side) } }
        let pictures: [(String, Int, [UInt8])] = [
            ("four colours", 4, picture(4) { x, y in x < 2 ? (y < 2 ? [234, 67, 53, 255] : [52, 168, 83, 255]) : (y < 2 ? [66, 133, 244, 255] : [251, 188, 5, 255]) }),
            ("white with a red heart", 4, picture(4) { x, y in x == 1 && (1...2).contains(y) ? [255, 0, 0, 255] : [255, 255, 255, 255] }),
            ("a black glyph", 4, picture(4) { x, _ in x == 2 ? [20, 20, 20, 255] : [0, 0, 0, 0] }),
            ("half through", 4, picture(4) { x, y in y == 0 ? [0, 60, 90, 128] : x == 0 ? [10, 80, 120, 200] : [0, 0, 0, 40] }),
            ("nothing", 2, picture(2) { _, _ in [0, 0, 0, 0] }),
        ]
        let samples: [[String: Any]] = pictures.map { name, side, rgba in
            let main = FavoriteSelectionTint.mainColor(rgba: rgba, width: side, height: side), icon = FavoriteSelectionTint.sample(rgba: rgba, width: side, height: side)
            var out: [String: Any] = ["name": name, "side": side, "rgba": rgba.map(Int.init), "sample": icon, "main": main as Any? ?? NSNull()]
            for dark in [false, true] {
                let rim = FavoriteRim.arc(mainColor: main, dark: dark), fill = FavoriteFill.arc(mainColor: main, dark: dark)
                out[dark ? "dark" : "light"] = ["rim": rim.colors[0], "rimAlpha": rim.opacity, "fill": fill.color, "fillAlpha": fill.alpha, "logo": FavoriteSelectionTint.colors(iconColors: icon, dark: dark)] as [String: Any]
            }
            return out
        }
        try Self.written("tint-samples.json", samples)
    }
}
