import Foundation

/// The window's ground on Windows and Linux where the desktop shows through it: the Mac's own layers (`SidebarBackdrop`'s dim and
/// lift over what is behind, then the theme's colours at their opacity), as CSS backgrounds to lay over the system's blur.
/// A theme the Mac draws over its material has one, and every theme under Settings ▸ "Translucent sidebar".
public struct DesktopGlass: Codable, Equatable, Sendable {
    /// Over a blurred desktop: Windows 11's acrylic, KWin's blur.
    public var blurred: String
    /// Over one that shows sharp, where the desktop composes windows but blurs nothing. Only for who asked for glass; a theme
    /// alone keeps its opaque ground there.
    public var sharp: String?
    /// The window isn't in front: flat, as the Mac's.
    public var resting: String

    /// How much of a sharp desktop may show: the text of a window behind must not be read with the sidebar's own.
    public static let sharpShare = 0.12

    /// One grey over what is behind that does what `backdrop` does to it: out = lift + (1 − lift)(1 − dim) · behind. With
    /// `limit`, no more than that share of what is behind comes through, a middle grey in place of the rest.
    static func veil(dim: Double, lift: Double, limit: Double = 1) -> (grey: Double, alpha: Double) {
        let through = (1 - lift) * (1 - dim), kept = min(through, limit), alpha = 1 - kept
        return (alpha > 0 ? (lift + 0.5 * (through - kept)) / alpha : 0, alpha)
    }

    /// What the light imported themes are laid over (the Mac's CraTuning), and the dark ones (ShellView.resolvedBackdrop).
    static let light = SidebarBackdrop.Vibrant(dim: 0.36, liftTop: 0.35, liftBottom: 0.37, dimInactive: 1, liftInactive: 0.28)
    static let dark = SidebarBackdrop(source: .blur, dim: 0.804, liftTop: 0.287, liftBottom: 0.287)
    /// Settings ▸ "Translucent sidebar" under a dark theme, on Windows and Linux: the Mac's `SidebarGlass.dark` lets so little through that
    /// a near-black theme looks solid. This lets the most through that keeps the titles, `titleShare` of white, readable over a white
    /// window on each of the theme's `colours`; a theme they can't be read on keeps the Mac's.
    static func clearDark(under colours: [SpaceGradient.RGBA]) -> SidebarBackdrop {
        let lift = 0.02
        func reads(_ dim: Double) -> Bool {
            let behind = lift + (1 - lift) * (1 - dim)
            return colours.allSatisfy { colour in
                let ground = RGB(behind, behind, behind).mixed(with: RGB(colour.r, colour.g, colour.b), colour.a)
                let title = ground.mixed(with: .white, titleShare)
                return AskOnPageTone.contrast((title.r, title.g, title.b), (ground.r, ground.g, ground.b)) >= 4.55
            }
        }
        guard let dim = stride(from: 0.55, through: 0.8, by: 0.01).first(where: { reads($0) }) else {
            return SidebarGlass.backdrop(dark: true, active: true, fullscreen: false, reduceTransparency: false, tintAvailable: false)
        }
        return SidebarBackdrop(source: .blur, dim: dim, liftTop: lift, liftBottom: lift)
    }
    /// DesktopPalette's white titles.
    static let titleShare = 0.92
    /// The share of the theme's own opacity its colours keep there.
    static let clearDarkTint = 0.6
    static let darkResting = SidebarBackdrop(source: .none, dim: 1, liftTop: 0.936, liftBottom: 0.936)

    /// The layer under the colours of a see-through theme that is `resolved` for the light or dark there is.
    static func backdrop(_ theme: SpaceTheme, dark: Bool, lightMaterial: Bool, macOSDark: Bool, active: Bool) -> SidebarBackdrop {
        let over = theme.drawnOverMaterial
        if !over, dark { return active ? Self.dark : darkResting }
        return .resolve(solid: over, active: active, fullscreen: false, reduceTransparency: false, tintAvailable: false, vibrant: light,
                        lightMaterial: lightMaterial, darkGradient: theme.drawnOverDarkGradientMaterial,
                        oneColour: theme.solid && theme.lightTranslucency != true, macOSDark: macOSDark)
    }

    static func css(_ backdrop: SidebarBackdrop, limit: Double = 1) -> String {
        let stop = { (lift: Double) -> String in
            let veil = veil(dim: backdrop.dim, lift: lift, limit: limit), c = DesktopPalette.css(RGB(veil.grey, veil.grey, veil.grey))
            return veil.alpha >= 1 ? c : "\(c.dropLast()) / \((veil.alpha * 1000).rounded() / 1000))"
        }
        return "linear-gradient(180deg, \(stop(backdrop.liftTop)), \(stop(backdrop.liftBottom)))"
    }
}

/// What a window of the system lets the interface do, as the engine says it (glass.cc).
public enum DesktopBehind: String, Codable, Sendable {
    case opaque, sharp, blurred
}
