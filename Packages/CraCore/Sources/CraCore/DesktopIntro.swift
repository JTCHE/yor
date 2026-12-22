import Foundation

/// The first launch's show for the Windows and Linux interface, which draws each frame itself: frames of FirstLaunchIntro
/// at some moments, that its own sums are checked against (desktop/ui/test).
public enum DesktopIntro {
    struct Sample: Encodable {
        struct Dot: Encodable { var center: [Double]; var size, opacity, ripple, rippleOpacity: Double }
        struct Stroke: Encodable { var first, middle, last: [Double]; var width, outline: Double }
        var t: Double
        var skippedAt: Double?
        var stage, show: Double
        var dots: [Dot]
        var strokes: [Stroke]
        var cover: [Double]
        var ended: Bool
    }

    public static var samples: String {
        func r(_ v: Double) -> Double { (v * 1000).rounded() / 1000 }
        func at(_ p: CGPoint) -> [Double] { [r(Double(p.x)), r(Double(p.y))] }
        func sample(_ t: Double, _ skipped: Double? = nil) -> Sample {
            let f = FirstLaunchIntro.frame(at: t, skippedAt: skipped)
            return Sample(t: t, skippedAt: skipped, stage: r(f.stage), show: r(f.show),
                          dots: f.dots.map { .init(center: at($0.center), size: r($0.size), opacity: $0.opacity, ripple: r($0.ripple), rippleOpacity: r($0.rippleOpacity)) },
                          strokes: (f.mark?.strokes ?? []).map {
                              .init(first: at($0.points[0]), middle: at($0.points[$0.points.count / 2]), last: at($0.points[$0.points.count - 1]), width: r($0.width), outline: r($0.outline))
                          }, cover: [f.cover.mark, f.cover.title, f.cover.body, f.cover.button].map(r), ended: f.ended)
        }
        let all = stride(from: 0, through: 5.2, by: 0.325).map { sample($0) } + [sample(1.2, 1), sample(1.39, 1), sample(1.5, 1), sample(4.3, 4.2)]
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        return String(decoding: (try? encoder.encode(all)) ?? Data(), as: UTF8.self) + "\n"
    }
}
