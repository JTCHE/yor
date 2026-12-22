import CraCore
import Foundation
import Testing

@Suite struct DesktopThemeEditorTests {
    private func editor(_ key: [String] = ["#F25E6B"], _ appearance: String = "light") -> DesktopThemeEditor {
        DesktopThemeEditor(theme: SpaceThemeVariants.theme(key: key, intensity: 0.5, noise: 0.2, appearance: appearance, wheel: .complimentary),
                           forcedDark: nil, lastPage: 3)
    }
    private let centre = DesktopThemeEditor.padSide / 2

    @Test func openingLeavesTheThemeAndShowsItsPage() {
        let e = editor()
        #expect(e.page == 0 && e.key == ["#F25E6B"] && e.theme.intensity == 0.5)
        #expect(editor(["#123456"]).page == 3)
        #expect(DesktopThemeEditor(theme: e.theme, forcedDark: true, lastPage: 9).appearance == "dark")
    }

    @Test func aPressOnTheEmptyPadBringsTheMainKnobThere() {
        var e = editor()
        let p = CGPoint(x: centre + 120, y: centre)
        #expect(e.run(.press(p)) && abs(e.knobs[0].x - p.x) < 0.01 && abs(e.knobs[0].y - p.y) < 0.01)
        #expect(e.theme.key == e.key && e.key != ["#F25E6B"])
        #expect(e.run(.drag(CGPoint(x: centre, y: centre + 60))) && abs(e.knobs[0].y - centre - 60) < 0.01)
        #expect(e.run(.release) && !e.run(.drag(p)))
    }

    @Test func aPressOnAKnobOnlyTakesIt() {
        var e = editor()
        let k = e.knobs[0], key = e.key
        #expect(e.run(.press(CGPoint(x: k.x + 5, y: k.y))) && e.run(.drag(CGPoint(x: k.x + 6, y: k.y))) && e.key == key)
        #expect(e.run(.drag(CGPoint(x: k.x + 30, y: k.y))) && e.key != key)
    }

    @Test func coloursComeAndGo() {
        var e = editor()
        #expect(e.run(.add) && e.key.count == 2 && e.run(.add) && e.key.count == 3 && !e.run(.add))
        #expect(e.run(.remove) && e.run(.remove) && e.run(.remove) && !e.run(.remove))
        #expect(e.key.isEmpty && !e.controls && !e.run(.intensity(1)) && !e.run(.turn(1)) && !e.run(.dialCentre))
        #expect(e.theme == SpaceThemeVariants.theme(key: [], intensity: 0.5, noise: 0.2, appearance: "light", wheel: e.wheel))
        #expect(e.run(.swatch(3)) && e.key == [SpaceColorPresets.brand[3]])
        #expect(e.run(.page(1)) && e.run(.swatch(0)) && e.key.count == 3 && e.wheel == .analogous)
        #expect(!e.run(.page(5)) && !e.run(.page(-1)) && !e.run(.swatch(9)))
    }

    @Test func theSliderTheDialAndTheField() {
        var e = editor()
        #expect(e.run(.intensity(1.4)) && e.theme.intensity == 1)
        #expect(e.run(.turn(0.26)) && e.noise == 0.25 && e.theme.noise == 0.25)
        #expect(e.run(.dialCentre) && e.texture == .sand && e.theme.texture == .sand)
        #expect(e.run(.hex("#6cbad9")) && e.key.first?.uppercased() == "#6CBAD9" && !e.run(.hex("nope")))
        #expect(e.run(.appearance("auto")) && e.theme.dark != nil && !e.run(.appearance("blue")))
    }

    @Test func theLook() {
        var e = editor()
        let look = DesktopThemeEditorLook(e, systemDark: true)
        #expect(look.light && look.knobs.count == 1 && look.hex == "#F25E6B" && look.pages.count == 5 && look.lit.count == 20)
        #expect(look.lit.filter { $0 }.count == 5 && look.grain?.texture == .grain && look.grain?.size == 48)
        #expect(e.run(.turn(0)) && DesktopThemeEditorLook(e, systemDark: true).grain == nil)
        #expect(e.run(.appearance("auto")) && !DesktopThemeEditorLook(e, systemDark: true).light)
    }
}
