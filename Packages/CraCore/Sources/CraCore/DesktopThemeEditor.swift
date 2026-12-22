import Foundation

/// The theme editor (Edit Theme Color…) of the Windows and Linux app: what SpaceStyleEditor.swift's pad, swatches,
/// slider, dial and hex field do on the Mac, as commands on one value. The drawing is desktop/ui's ThemeEditor.svelte.
public struct DesktopThemeEditor: Equatable, Sendable {
    public private(set) var theme: SpaceTheme
    public private(set) var key: [String]
    public private(set) var wheel: SpaceThemeWheel
    public private(set) var intensity: Double
    public private(set) var noise: Double
    public private(set) var texture: ThemeOverlay
    /// "auto", "light" or "dark".
    public private(set) var appearance: String
    public private(set) var page: Int
    /// Where the pointer last put the first colour (#1196).
    private var held: SpaceColorWheel.Place?
    /// The knob a press took, where it began, and whether the pointer has left that place (#1330).
    private var dragging: Int?
    private var pressed: CGPoint?

    /// The pad's side: a press is in points from its top left corner.
    public static let padSide = 340.0

    /// `lastPage`: the swatches' page shown last, for a colour on none of them.
    public init(theme: SpaceTheme, pad: ThemePad? = nil, forcedDark: Bool?, lastPage: Int) {
        let opened = pad ?? theme.pad
        self.theme = theme
        key = opened.key
        wheel = opened.wheel
        intensity = theme.intensity
        noise = theme.noise
        texture = theme.texture
        appearance = SpaceTheme.themeEditorAppearance(theme.appearance, forcedDark: forcedDark)
        page = SpaceColorPresets.page(of: opened.key) ?? (SpaceColorPresets.pages.indices.contains(lastPage) ? lastPage : 0)
    }

    public enum Action: Equatable, Sendable {
        case press(CGPoint), drag(CGPoint), release
        /// A swatch of the page shown.
        case swatch(Int)
        case page(Int)
        case add, remove
        case appearance(String)
        case intensity(Double)
        /// The dial's knob, from twelve o'clock round (0…1).
        case turn(Double)
        case dialCentre
        case hex(String)
    }

    /// False for what the editor doesn't take now: a control that is off, a code that isn't a colour.
    public mutating func run(_ action: Action) -> Bool {
        let was = self
        switch action {
        case .press(let p):
            let knob = SpaceColorWheel.knobUnder(p, knobs: drawn)
            dragging = knob ?? 0
            pressed = knob == nil ? nil : p
            if knob == nil { place(0, at: p) }
        case .drag(let p):
            guard let dragging else { return false }
            if let pressed, !SpaceColorWheel.pressMoves(onKnob: true, from: pressed, to: p) { return true }
            pressed = nil
            place(dragging, at: p)
        case .release: (dragging, pressed) = (nil, nil)
        case .swatch(let i):
            let shown = SpaceColorPresets.pages[page]
            guard shown.swatches.indices.contains(i) else { return false }
            (key, wheel) = (shown.swatches[i], shown.wheel)
        case .page(let p):
            guard SpaceColorPresets.pages.indices.contains(p) else { return false }
            page = p
        case .add:
            guard SpaceColorWheel.canAdd(key) else { return false }
            (key, wheel) = SpaceColorWheel.adding(to: key, wheel: wheel, held: held)
        case .remove:
            guard SpaceColorWheel.canRemove(key.count) else { return false }
            key = SpaceColorWheel.removing(from: key, wheel: wheel, held: held)
        case .appearance(let a):
            guard ["auto", "light", "dark"].contains(a) else { return false }
            appearance = a
        case .intensity(let v):
            guard controls else { return false }
            intensity = min(max(v, 0), 1)
        case .turn(let t):
            guard controls else { return false }
            noise = SpaceStyleControls.dialValue(turn: t)
        case .dialCentre:
            guard controls else { return false }
            (noise, texture) = SpaceStyleControls.dialClick(noise: noise, texture: texture)
        case .hex(let code):
            guard let entered = SpaceThemeHex.entered(code, key: key, wheel: wheel) else { return false }
            (key, held) = (entered, nil)
        }
        rebuild(from: was)
        return true
    }

    /// Opening the editor leaves the theme as it is; the first change rebuilds it from the pad.
    private mutating func rebuild(from was: DesktopThemeEditor) {
        guard (key, intensity, noise) != (was.key, was.intensity, was.noise) || (wheel, texture, appearance) != (was.wheel, was.texture, was.appearance)
        else { return }
        theme = SpaceThemeVariants.edited(from: theme, previousKey: was.key, previousAppearance: was.appearance, previousWheel: was.wheel,
                                          key: key, intensity: intensity, noise: noise, appearance: appearance, wheel: wheel, texture: texture)
    }

    private mutating func place(_ knob: Int, at p: CGPoint) {
        let dx = p.x - Self.padSide / 2, dy = p.y - Self.padSide / 2
        (key, held) = SpaceColorWheel.dragged(key, handle: knob, hue: atan2(dy, dx) * 180 / .pi,
                                              saturation: SpaceColorWheel.padSaturation(distance: hypot(dx, dy)), wheel: wheel, held: held)
    }

    /// The slider and the dial are off with no colour on the pad (#1214).
    public var controls: Bool { SpaceStyleControls.enabled(key: key) }

    /// The knobs' centres, first colour first.
    public var knobs: [CGPoint] {
        SpaceColorWheel.knobs(key, wheel: wheel, held: held).map { k in
            let a = k.hue * .pi / 180
            return CGPoint(x: Self.padSide / 2 + k.distance * cos(a), y: Self.padSide / 2 + k.distance * sin(a))
        }
    }

    private var drawn: [(centre: CGPoint, radius: CGFloat)] {
        knobs.enumerated().map { (centre: $1, radius: $0 == 0 ? 22 : 13.5) }
    }
}

/// What ThemeEditor.svelte draws.
public struct DesktopThemeEditorLook: Encodable, Equatable, Sendable {
    public struct Knob: Encodable, Equatable, Sendable { public var colour: String; public var x, y: Double }
    public struct Grain: Encodable, Equatable, Sendable { public var texture: ThemeOverlay; public var opacity: Double; public var size: Double }
    /// The card is light, its ink black.
    public var light: Bool
    public var knobs: [Knob]
    public var hex: String
    public var canAdd: Bool, canRemove: Bool
    public var appearance: String
    public var page: Int
    /// Each page's nine swatches, one colour or three.
    public var pages: [[[String]]]
    /// False: the slider and the dial draw `SpaceStyleControls.disabledLook`.
    public var controls: Bool
    public var intensity: Double
    /// The wave's height either side of its middle, and the thumb at rest.
    public var wave: Double
    public var thumb: [Double]
    public var noise: Double
    /// Each of the dial's dots, from twelve o'clock.
    public var lit: [Bool]
    /// The dial's centre; nil: an empty ring.
    public var grain: Grain?

    public init(_ editor: DesktopThemeEditor, systemDark: Bool) {
        light = SpaceTheme.isLight(editor.appearance, systemDark: systemDark)
        knobs = zip(editor.key, editor.knobs).map { .init(colour: $0, x: ($1.x * 100).rounded() / 100, y: ($1.y * 100).rounded() / 100) }
        hex = SpaceThemeHex.shown(editor.key)
        canAdd = SpaceColorWheel.canAdd(editor.key)
        canRemove = SpaceColorWheel.canRemove(editor.key.count)
        appearance = editor.appearance
        page = editor.page
        pages = SpaceColorPresets.pages.map(\.swatches)
        controls = editor.controls
        intensity = editor.intensity
        wave = SpaceStyleControls.waveAmplitude(value: editor.intensity)
        let size = SpaceStyleControls.thumbSize(value: editor.intensity, held: false)
        thumb = [size.width, size.height]
        noise = editor.noise
        lit = (0..<SpaceStyleControls.dialSteps).map {
            editor.controls && SpaceStyleControls.dotLit($0, of: SpaceStyleControls.dialSteps, noise: editor.noise)
        }
        grain = editor.controls && SpaceStyleControls.dialCentre(noise: editor.noise) == .grain
            ? .init(texture: editor.texture, opacity: 0.15 + 0.6 * editor.noise,
                    size: Double(ThemeGrain.points) * ThemeGrain.knobScale(editor.texture)) : nil
    }
}
