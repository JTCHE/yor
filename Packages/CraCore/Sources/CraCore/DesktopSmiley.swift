import Foundation

/// ShortcutsSmiley as the Windows and Linux interface plays it (desktop/ui/src/smiley.json): its lines' measures, and its pose
/// at every frame of 60 a second.
public enum DesktopSmiley {
    static let fps = 60.0

    public static var json: String {
        typealias S = ShortcutsSmiley
        func n(_ v: Double) -> String {
            let text = String(format: "%.2f", v == 0 ? 0 : v)
            return text.replacingOccurrences(of: "\\.?0+$", with: "", options: .regularExpression)
        }
        let measures: [(String, Double)] = [
            ("fps", fps), ("stroke", Double(S.stroke)), ("eyeX", Double(S.eyeX)), ("eyeFoot", Double(S.eyeFoot)), ("eyeHeight", Double(S.eyeHeight)),
            ("mouthX", Double(S.mouthX)), ("mouthY", Double(S.mouthY)), ("mouthPull", Double(S.mouthPull)), ("neck", Double(S.neck)),
        ]
        let poses = (0...Int(S.duration * fps)).map { frame in
            let p = S.pose(at: Double(frame) / fps)
            return "[" + [p.tilt, p.x, p.y, p.left, p.right].map { n(Double($0)) }.joined(separator: ",") + "]"
        }
        return "{\n" + measures.map { "  \"\($0.0)\": \(n($0.1)),\n" }.joined() + "  \"poses\": [" + poses.joined(separator: ",") + "]\n}\n"
    }
}
