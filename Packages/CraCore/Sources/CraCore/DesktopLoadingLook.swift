import Foundation

/// The Mac's numbers for the loading bar (LoadingIndicator), as the interface of Windows and Linux reads them.
public enum DesktopLoadingLook {
    public static var json: String {
        typealias L = LoadingIndicator
        let numbers: [(String, Double)] = [
            ("pill", L.pillWidth), ("track", L.trackWidth), ("height", L.height), ("band", L.topBand), ("bright", L.brightAlpha), ("dim", L.trackAlpha),
            ("pulse", L.pulsePeriod), ("sweep", L.sweepPeriod), ("expand", L.expandDuration), ("finish", L.finishDuration), ("finishWidth", L.finishWidth), ("trackDelay", L.trackDelay),
        ]
        let round = { (n: Double) in (n * 10000).rounded() / 10000 }
        let pulses = L.pulseKeyframes.map { "[\(round($0.time)), \(round($0.opacity))]" }, sweeps = L.sweepKeyframes.map { "[\(round($0.time)), \(round($0.start)), \(round($0.end))]" }
        return "{\n" + numbers.map { "  \"\($0.0)\": \(round($0.1)),\n" }.joined()
            + "  \"pulses\": [\(pulses.joined(separator: ", "))],\n  \"sweeps\": [\(sweeps.joined(separator: ", "))]\n}\n"
    }
}
